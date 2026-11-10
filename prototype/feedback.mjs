const encoder=new TextEncoder();
export const categories={arabicForm:'Arabic form looks wrong',meaning:'Meaning needs work',example:'Example needs work',missingData:'Something is missing',other:'Something else'};
export function validateReport(r){
 const c=r?.context;
 if(c&&(!c.datasetVersion||!Number.isInteger(c.senseRevision)||c.senseRevision<1))throw new Error('Refresh the dictionary before reporting this entry.');
 if(r?.schemaVersion!==1||!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(r.id)||!categories[r.category]||!['queued','submitted','draft'].includes(r.delivery)||typeof r.comment!=='string'||!r.comment.trim()||encoder.encode(r.comment).length>8000||typeof r.suggestedText!=='string'||encoder.encode(r.suggestedText).length>2000||!c||!['sense','inflection','example'].includes(c.target)||!Number.isInteger(c.senseRevision)||c.senseRevision<1||['datasetVersion','root','lexemeID','senseID'].some(k=>typeof c[k]!=='string'||!c[k])||(c.target==='inflection'&&(!c.cellID||typeof c.cellID!=='string'))||typeof c.displayedText!=='string'||encoder.encode(JSON.stringify(c)).length>8192||!Number.isFinite(Date.parse(r.createdAt)))throw new Error('Add a short description of what needs correcting.');
 return r;
}
export function meaningContext(entry,form){return {datasetVersion:form.datasetVersion??'',root:entry.id,lexemeID:form.lexemeID,senseID:form.id,senseRevision:form.senseRevision??0,target:'sense',displayedText:form.meaning,...(form.source?{sourceURL:form.source}:{})};}
export function cellContext(entry,form,section,row){
 const f=row.features;const cellID=f?[f.aspect,f.mood,f.voice,f.person,f.number,f.gender].join(':'):section.id+':'+row.id;
 return {...meaningContext(entry,form),target:'inflection',cellID,cellLabel:section.title+' · '+row.label,displayedText:row.variants.map(v=>v.text).join(' / '),...(row.generatorVersion?{generatorVersion:row.generatorVersion}:{})};
}
export function summaryContext(entry,form,index){
 const keys=['perfect:notApplicable:active:third:singular:masculine','imperfect:indicative:active:third:singular:masculine','imperative:notApplicable:active:second:singular:masculine'];
 return {...meaningContext(entry,form),target:'inflection',cellID:keys[index],cellLabel:['Past · he','Present · he','Imperative · you (m. sg.)'][index],displayedText:[form.arabic,form.present,form.imperative][index]??''};
}
export const configured=c=>c?.schemaVersion===1&&/^https:\/\/[a-z0-9]+\.supabase\.co\/?$/.test(c.projectURL)&&/^sb_publishable_[A-Za-z0-9_-]{6,}$/.test(c.publishableKey);
export class FeedbackClient {
 constructor({config,storage,fetcher=fetch,now=()=>Date.now()}){this.config=config;this.storage=storage;this.fetcher=fetcher;this.now=now;this.sessionKey='juthoor.feedback.session:'+config.projectURL;this.authTask=null;}
 async token(refresh=false){
  if(this.authTask)return (await this.authTask).access_token;
  const session=JSON.parse(this.storage.getItem(this.sessionKey)??'null');
  if(!refresh&&session?.access_token&&session.expires_at>this.now()/1000+60)return session.access_token;
  this.authTask=(async()=>{
   const path=session?'auth/v1/token?grant_type=refresh_token':'auth/v1/signup';
   const response=await this.request(path,session?{refresh_token:session.refresh_token}:{});
   if(!response.ok)throw new Error('The review connection needs attention. Your report is saved on this device.');
   const next=await response.json();next.expires_at??=this.now()/1000+next.expires_in;
   if(!next.access_token||!next.refresh_token||!Number.isFinite(next.expires_at))throw new Error('The review session could not be confirmed.');
   const kept={access_token:next.access_token,refresh_token:next.refresh_token,expires_at:next.expires_at};
   this.storage.setItem(this.sessionKey,JSON.stringify(kept));return kept;
  })();
  try{return (await this.authTask).access_token;}finally{this.authTask=null;}
 }
 async request(path,body,token){
  const headers={'Content-Type':'application/json',apikey:this.config.publishableKey};if(token)headers.Authorization='Bearer '+token;
  return this.fetcher(this.config.projectURL.replace(/\/$/,'')+'/'+path,{method:'POST',headers,body:JSON.stringify(body),signal:AbortSignal.timeout(20000)});
 }
 async send(report){
  validateReport(report);
  if(report.delivery!=='queued')throw new Error('This report is kept on this device.');
  if(!configured(this.config))throw new Error('The review connection is not ready yet. Your report is saved on this device.');
  if(report.destination&&report.destination!==this.config.projectURL)throw new Error('This report belongs to a different beta connection.');
  const body={p_id:report.id,p_context:report.context,p_category:report.category,p_comment:report.comment,p_suggestion:report.suggestedText,p_client_created_at:report.createdAt};
  let response=await this.request('rest/v1/rpc/submit_feedback',body,await this.token());
  if(response.status===401)response=await this.request('rest/v1/rpc/submit_feedback',body,await this.token(true));
  if(!response.ok)throw new Error('The review service couldn’t accept the report yet. Please retry later.');
  const receipt=await response.json();if(typeof receipt!=='string'||receipt.toLowerCase()!==report.id)throw new Error('Delivery wasn’t confirmed. Your saved report can be retried safely.');
 }
}
export class FeedbackOutbox {
 constructor(storage,client){this.storage=storage;this.client=client;this.key='juthoor.feedback.reports.v1';this.reports=JSON.parse(storage.getItem(this.key)??'[]');if(!Array.isArray(this.reports))throw new Error('Earlier reports could not be loaded.');this.reports.forEach(validateReport);this.flushing=null;}
 persist(reports){this.storage.setItem(this.key,JSON.stringify(reports));this.reports=reports;}
 hold(id){if(this.flushing)return;this.persist(this.reports.map(r=>r.id===id&&r.delivery==='queued'?{...r,delivery:'draft',lastError:undefined}:r));}
 resume(id){if(this.flushing)return;this.persist(this.reports.map(r=>r.id===id&&r.delivery==='draft'?{...r,delivery:'queued'}:r));}
 add(context,category,comment,suggestedText){
  const report=validateReport({schemaVersion:1,id:crypto.randomUUID(),createdAt:new Date().toISOString(),context,category,comment:comment.trim(),suggestedText:suggestedText.trim(),delivery:'queued',...(configured(this.client.config)?{destination:this.client.config.projectURL}:{})});
  this.persist([...this.reports,report]);return report.id;
 }
 async flush(){
  if(this.flushing)return this.flushing;
  this.flushing=(async()=>{
   for(const pending of this.reports.filter(r=>r.delivery==='queued')){
    const report={...pending};
    if(!report.destination&&configured(this.client.config))report.destination=this.client.config.projectURL;
    try{await this.client.send(report);report.delivery='submitted';report.submittedAt=new Date().toISOString();delete report.lastError;}
    catch(error){report.lastError=error instanceof Error?error.message:'Couldn’t connect. Your report is saved and can be retried.';}
    this.persist(this.reports.map(r=>r.id===report.id?report:r));
   }
  })();
  try{await this.flushing;}finally{this.flushing=null;}
 }
}
