import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {test} from 'node:test';
import {FeedbackClient,FeedbackOutbox,validateReport,configured,meaningContext,cellContext} from '../prototype/feedback.mjs';
const fixture=JSON.parse(readFileSync('tests/fixtures/feedback-report.json','utf8'));
const config={schemaVersion:1,projectURL:'https://abcdefghijklmnopqrst.supabase.co',publishableKey:'sb_publishable_test_fixture_only'};
class MemoryStorage {
 constructor(){this.values=new Map();this.fail=false;}
 getItem(k){return this.values.get(k)??null;}
 setItem(k,v){if(this.fail)throw new Error('Storage full');this.values.set(k,v);}
}
const response=(data,status=200)=>new Response(JSON.stringify(data),{status,headers:{'Content-Type':'application/json'}});
test('context retains sense revision, exact grammar cell, generator version and displayed text',()=>{
 const root=JSON.parse(readFileSync('prototype/preview-data.json','utf8')).find(e=>e.id==='كتب');const form=root.forms.find(f=>f.number===1);
 const context=meaningContext(root,form);assert.equal(context.senseID,form.id);assert.equal(context.senseRevision,1);assert.equal(context.datasetVersion,form.datasetVersion);
 const section=form.conjugation.find(s=>s.id==='jussive');const row=section.rows.find(r=>r.id==='3ms');const cell=cellContext(root,form,section,row);
 assert.equal(cell.cellID,fixture.context.cellID);assert.equal(cell.displayedText,'يَكْتُبْ');assert.equal(cell.generatorVersion,fixture.context.generatorVersion);
});
test('invalid report fields, huge content and missing cell identity fail',()=>{
 validateReport(fixture);
 for(const change of [r=>r.comment=' ',r=>r.id='not-a-uuid',r=>r.comment='x'.repeat(8001),r=>r.suggestedText='x'.repeat(2001),r=>delete r.context.cellID,r=>r.context.senseRevision=0,r=>r.delivery='approved',r=>r.createdAt='bad']){
  const r=structuredClone(fixture);change(r);assert.throws(()=>validateReport(r));
 }
});
test('publishable config rejects service keys, HTTP, URLs with credentials and foreign hosts',()=>{
 assert.equal(configured(config),true);
 for(const c of [{...config,publishableKey:'sb_secret_DO_NOT_USE'},{...config,projectURL:'http://abcdefghijklmnopqrst.supabase.co'},{...config,projectURL:'https://evil.test'},{...config,projectURL:'https://user@abcdefghijklmnopqrst.supabase.co'}])assert.equal(configured(c),false);
});
test('anonymous session and RPC forward user JWT, never a public key as bearer',async()=>{
 const storage=new MemoryStorage(),calls=[];
 const client=new FeedbackClient({config,storage,fetcher:async(url,options)=>{
  calls.push({url,options});return url.endsWith('/signup')?response({access_token:'user-jwt',refresh_token:'refresh',expires_in:3600}):response(fixture.id);
 }});
 await client.send(fixture);assert.equal(calls.length,2);assert.equal(calls[0].options.headers.Authorization,undefined);
 assert.equal(calls[1].options.headers.Authorization,'Bearer user-jwt');assert.equal(calls[1].options.headers.apikey,config.publishableKey);
 const body=JSON.parse(calls[1].options.body);assert.equal(body.p_id,fixture.id);assert.deepEqual(body.p_context,fixture.context);
 assert.equal(body.reporter_id,undefined);assert.equal(body.review_status,undefined);
});
test('401 refreshes once then resends identical report ID/body',async()=>{
 const storage=new MemoryStorage(),calls=[];let rpcs=0;
 const client=new FeedbackClient({config,storage,fetcher:async(url,options)=>{
  calls.push({url,options});if(url.includes('/signup'))return response({access_token:'old',refresh_token:'refresh',expires_in:3600});
  if(url.includes('/token?'))return response({access_token:'new',refresh_token:'rotated',expires_in:3600});
  return ++rpcs===1?response({},401):response(fixture.id);
 }});
 await client.send(fixture);assert.equal(calls.length,4);assert.equal(calls[1].options.body,calls[3].options.body);
 assert.equal(calls[3].options.headers.Authorization,'Bearer new');
});
test('parallel token requests share anonymous sign-in rather than creating extra accounts',async()=>{
 const storage=new MemoryStorage();let calls=0;
 const client=new FeedbackClient({config,storage,fetcher:async()=>{calls++;return response({access_token:'one',refresh_token:'refresh',expires_in:3600});}});
 assert.deepEqual(await Promise.all([client.token(),client.token()]),['one','one']);assert.equal(calls,1);
});
test('offline saved report survives reload, retries same ID and marks delivery only after receipt',async()=>{
 const storage=new MemoryStorage();let online=false;const ids=[];
 const client={config,async send(r){ids.push(r.id);if(!online)throw new Error('Offline');}};
 const queue=new FeedbackOutbox(storage,client),id=queue.add(fixture.context,fixture.category,fixture.comment,'');
 await queue.flush();assert.equal(queue.reports[0].delivery,'queued');assert.equal(queue.reports[0].lastError,'Offline');
 const reloaded=new FeedbackOutbox(storage,client);online=true;await reloaded.flush();
 assert.deepEqual(ids,[id,id]);assert.equal(reloaded.reports[0].delivery,'submitted');assert.equal(reloaded.reports[0].lastError,undefined);
 await reloaded.flush();assert.equal(ids.length,2);
});
test('failed durable save never starts network delivery or destroys earlier reports',async()=>{
 const storage=new MemoryStorage();let sends=0;const queue=new FeedbackOutbox(storage,{config,async send(){sends++;}});
 queue.add(fixture.context,fixture.category,fixture.comment,'');const before=storage.getItem(queue.key);storage.fail=true;
 assert.throws(()=>queue.add(fixture.context,'meaning','another note',''));assert.equal(storage.getItem(queue.key),before);assert.equal(sends,0);assert.equal(queue.reports.length,1);
});
test('corrupt saved data is preserved rather than overwritten',()=>{
 const storage=new MemoryStorage();storage.setItem('juthoor.feedback.reports.v1','bad json');
 assert.throws(()=>new FeedbackOutbox(storage,{config}));assert.equal(storage.getItem('juthoor.feedback.reports.v1'),'bad json');
});
test('unconfigured service makes no network call and wrong destination cannot leak reports',async()=>{
 let calls=0;const storage=new MemoryStorage();const fetcher=async()=>{calls++;throw new Error('Should not run');};
 await assert.rejects(new FeedbackClient({config:{},storage,fetcher}).send(fixture));
 await assert.rejects(new FeedbackClient({config,storage,fetcher}).send({...fixture,destination:'https://other.supabase.co'}));assert.equal(calls,0);
});
test('wrong receipt is never accepted as successful delivery',async()=>{
 const storage=new MemoryStorage();const client=new FeedbackClient({config,storage,fetcher:async url=>url.endsWith('/signup')?response({access_token:'user',refresh_token:'refresh',expires_in:3600}):response('not-the-report-id')});
 await assert.rejects(client.send(fixture),/confirmed/);
});
test('a queued report can be kept on device and resumed without deleting it',async()=>{
 const storage=new MemoryStorage();let sends=0;const queue=new FeedbackOutbox(storage,{config,async send(){sends++;}});
 const id=queue.add(fixture.context,fixture.category,fixture.comment,'');queue.hold(id);await queue.flush();
 assert.equal(sends,0);assert.equal(queue.reports[0].delivery,'draft');
 const reloaded=new FeedbackOutbox(storage,queue.client);reloaded.resume(id);await reloaded.flush();
 assert.equal(sends,1);assert.equal(reloaded.reports[0].id,id);assert.equal(reloaded.reports[0].delivery,'submitted');
});
