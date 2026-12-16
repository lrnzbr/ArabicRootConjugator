import {test} from 'node:test';
import assert from 'node:assert/strict';
import {pageSize,pageQuery,splitPage,readSession,authReturn} from '../portal/data.mjs';
test('pagination reaches records after the first server page without duplicating boundary rows',()=>{
 const source=Array.from({length:1205},(_,id)=>({id}));const seen=[];
 for(let offset=0;;offset+=pageSize){const page=splitPage(source.slice(offset,offset+pageSize+1));seen.push(...page.rows.map(r=>r.id));if(!page.hasNext)break;}
 assert.deepEqual(seen,source.map(r=>r.id));assert.equal(new Set(seen).size,1205);
});
test('pagination keeps ownership filters and rejects unsafe offsets',()=>{
 assert.equal(pageQuery('items?owner=eq.me&order=id',50),'items?owner=eq.me&order=id&limit=51&offset=50');
 for(const value of [-1,Infinity,1.2,'0'])assert.throws(()=>pageQuery('items',value));
});
test('malformed or expired-storage shape does not prevent public browsing',()=>{
 for(const value of ['not json','{}','null','{"access_token":"x"}'])assert.equal(readSession({getItem:()=>value}),null);
 const session={access_token:'x',refresh_token:'y',expires_at:100};assert.deepEqual(readSession({getItem:()=>JSON.stringify(session)}),session);
});

import {submissionKey,pendingSubmission,saveSubmission,confirmSubmission} from '../portal/submission.mjs';
test('an ambiguous send survives reload and edits cannot change the retry body',()=>{
 const entries=new Map();const storage={getItem:k=>entries.get(k)??null,setItem:(k,v)=>entries.set(k,v),removeItem:k=>entries.delete(k)};
 const key=submissionKey('https://project.test','user-1');
 const payload={root:'درس',lemma:'درس',translation:'study',language:'en',evidence:'Synthetic source'};
 const first=saveSubmission(storage,key,payload);payload.translation='edited';
 assert.equal(pendingSubmission(storage,key).payload.translation,'study');
 const retry=saveSubmission(storage,key,payload);assert.deepEqual(retry,first);
 confirmSubmission(storage,key,'wrong-id');assert.deepEqual(pendingSubmission(storage,key),first);
 confirmSubmission(storage,key,first.id);assert.equal(pendingSubmission(storage,key),null);
 assert.notEqual(submissionKey('https://project.test','user-2'),key);
});
test('corrupt queued suggestions are kept and do not get overwritten',()=>{
 let value='broken';const storage={getItem:()=>value,setItem:(k,v)=>{value=v;}};
 assert.throws(()=>saveSubmission(storage,'key',{}));assert.equal(value,'broken');
});

test('confirmation credentials leave the URL and cannot create a portal session',()=>{
 const result=authReturn('https://portal.test/portal/?view=apply#access_token=synthetic&refresh_token=synthetic-refresh&type=signup');
 assert.equal(result.cleanURL,'https://portal.test/portal/?view=apply');
 assert.match(result.message,/Sign in/);
 assert.deepEqual(Object.keys(result).sort(),['cleanURL','message']);
 assert.equal(authReturn('https://portal.test/portal/#ordinary-anchor'),null);
});
test('confirmation errors are scrubbed without echoing untrusted descriptions',()=>{
 const result=authReturn('https://portal.test/portal/#error=access_denied&error_description=%3Cscript%3Euntrusted%3C%2Fscript%3E');
 assert.equal(result.cleanURL,'https://portal.test/portal/');
 assert.match(result.message,/could not be completed/);assert.doesNotMatch(result.message,/untrusted|script/);
});
