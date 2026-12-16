import {submissionKey,pendingSubmission,saveSubmission,confirmSubmission} from './submission.mjs';
import {pageSize,pageQuery,splitPage,readSession,authReturn} from './data.mjs';
const $=s=>document.querySelector(s), content=$('#content'),status=$('#status');
let config,session=readSession(sessionStorage),identity={},view='public',busy=false;
const offsets={};
const el=(tag,text)=>Object.assign(document.createElement(tag),{textContent:text??''});
function message(s){status.textContent=s;}
const returned=authReturn(location.href);if(returned){history.replaceState(null,'',returned.cleanURL);message(returned.message);}
async function request(path,body,authenticated=true,retry=true){
 if(authenticated&&!session)throw Error('Sign in first.');
 if(authenticated&&session.expires_at<Date.now()/1000+60)await refresh();
 const r=await fetch(config.projectURL+'/'+path,{method:body===undefined?'GET':'POST',headers:{apikey:config.publishableKey,'Content-Type':'application/json',...(authenticated?{Authorization:'Bearer '+session.access_token}:{})},...(body===undefined?{}:{body:JSON.stringify(body)}),signal:AbortSignal.timeout(25000)});
 if(r.status===401&&authenticated&&retry){await refresh();return request(path,body,true,false);}
 const text=await r.text();let data;try{data=text?JSON.parse(text):null;}catch{throw Error('Unexpected server response.');}
 if(!r.ok)throw Error(data?.message||data?.msg||data?.error_description||'Request could not be completed.');return data;
}
function save(s){session=s;if(s){s.expires_at??=Date.now()/1000+s.expires_in;sessionStorage.setItem('awzaan.review.session',JSON.stringify(s));}else sessionStorage.removeItem('awzaan.review.session');}
async function refresh(){try{save(await request('auth/v1/token?grant_type=refresh_token',{refresh_token:session.refresh_token},false));}catch(e){save(null);throw Error('Please sign in again.');}}
const rpc=(name,body={})=>request('rest/v1/rpc/'+name,body);
async function account(){identity=session?await rpc('review_identity'):{};$('#identity').textContent=session?`Signed in · ${identity.admin?'Administrator':identity.expert?'Trusted expert':'Contributor'}`:'Browse publicly, or sign in to contribute.';$('#auth').hidden=!!session;$('#logout').hidden=!session;}
async function action(fn){
 if(busy)return;busy=true;const buttons=[...document.querySelectorAll('button')].map(b=>[b,b.disabled]);
 buttons.forEach(([b])=>b.disabled=true);message('Working…');
 try{await fn();}catch(e){message(e.message);}finally{busy=false;buttons.forEach(([b,disabled])=>{if(b.isConnected)b.disabled=disabled;});}
}
async function pagedRows(path,key){
 const offset=offsets[key]??0,{rows,hasNext}=splitPage(await request(pageQuery(path,offset)));
 const controls=el('div');controls.append(el('p',`Page ${Math.floor(offset/pageSize)+1}`));
 const previous=button(controls,'Previous page',async()=>{offsets[key]=Math.max(0,offset-pageSize);await render();message('');});previous.disabled=offset===0;
 const next=button(controls,'Next page',async()=>{offsets[key]=offset+pageSize;await render();message('');});next.disabled=!hasNext;
 content.append(controls);return rows;
}
function field(form,name,label,type='input'){const l=el('label',label),i=el(type);i.name=name;i.required=true;l.append(i);form.append(l);return i;}
function button(parent,label,fn){const b=el('button',label);b.type='button';b.onclick=()=>action(fn);parent.append(b);return b;}
function noteInput(parent){const label=el('label','Review explanation'),input=el('textarea');input.maxLength=4000;input.required=true;label.append(input);parent.append(label);return input;}
async function render(){
 document.querySelectorAll('[data-view]').forEach(b=>b.setAttribute('aria-current',String(b.dataset.view===view)));
 content.replaceChildren();
 if(view==='public'){
 content.append(el('h2','Expert-approved meanings'));const search=el('input');search.placeholder='Filter by root or translation';search.setAttribute('aria-label','Filter published meanings');content.append(search);const list=el('div');content.append(list);
 let offset=0,generation=0,timer;
 const controls=el('div');list.after(controls);
 const draw=async()=>{
  const current=++generation;const rows=await request('rest/v1/rpc/search_published_translations',{p_query:search.value,p_offset:offset,p_limit:pageSize+1},false);
  if(current!==generation)return;
  const page=splitPage(rows);list.replaceChildren();controls.replaceChildren();
  for(const r of page.rows){const card=el('article');card.append(el('h3',r.root+' · '+r.lemma),el('p',r.translation),el('p','Expert approved · '+new Date(r.published_at).toLocaleDateString()));list.append(card);}
  if(!list.children.length)list.append(el('p','No matching approved translations yet. Drafts stay in the review queue.'));
  const previous=button(controls,'Previous page',async()=>{offset=Math.max(0,offset-pageSize);await draw();message('');});previous.disabled=offset===0;
  const next=button(controls,'Next page',async()=>{offset+=pageSize;await draw();message('');});next.disabled=!page.hasNext;
 };
 search.oninput=()=>{clearTimeout(timer);generation++;offset=0;timer=setTimeout(()=>{draw().catch(e=>message(e.message));},300);};await draw();return;
 }
 if(!session){content.append(el('p','Sign in above to continue. Expert applicants need a confirmed email account.'));return;}
 if(view==='submit'){
 content.append(el('h2','Suggest a translation'),el('p','Every suggestion is reviewed by a trusted expert before publication. Approved translations and source details are public.'));
 const f=el('form');field(f,'root','Three root consonants');field(f,'lemma','Arabic verb or word');field(f,'translation','Suggested translation','textarea');const lang=field(f,'language','Translation language');lang.value='en';field(f,'evidence','Source, usage example, or explanation','textarea');const key=submissionKey(config.projectURL,identity.userID),saved=pendingSubmission(localStorage,key);
 if(saved){for(const [name,value] of Object.entries(saved.payload)){const input=f.elements.namedItem(name);if(input){input.value=value;input.disabled=true;}}content.append(el('p','A saved suggestion is waiting for confirmation. Retry keeps its original ID and text.'));}
 const send=el('button',saved?'Retry saved suggestion':'Send for expert review');f.append(send);
 f.onsubmit=e=>{e.preventDefault();action(async()=>{
  const d=Object.fromEntries(new FormData(f));if(d.root)d.root=d.root.replace(/[\sـ\u064b-\u065f\u0670]/g,'');
  const draft=saveSubmission(localStorage,key,d);
  for(const input of f.elements)if(input!==send)input.disabled=true;
  send.textContent='Retry saved suggestion';
  const receipt=await rpc('submit_translation',{p_id:draft.id,p_payload:draft.payload});if(receipt!==draft.id)throw Error('Delivery was not confirmed. Retry the saved suggestion.');confirmSubmission(localStorage,key,receipt);message('Sent for expert review.');await render();
 });};content.append(f);
 const rows=await pagedRows('rest/v1/translation_submissions?select=*&submitter_id=eq.'+identity.userID+'&order=created_at.desc,id','own');content.append(el('h3','Your submissions'));for(const r of rows){const c=el('article');c.append(el('h3',r.payload.root+' · '+r.payload.translation),el('p',r.status),el('p',r.review_note||'Awaiting expert review'));content.append(c);}return;
 }
 if(view==='apply'){
 content.append(el('h2','Apply as an Arabic expert'),el('p','Your application is visible only to you and administrators. Applying does not grant review access.'));const rows=await request('rest/v1/expert_applications?select=*&user_id=eq.'+identity.userID);if(rows.length){content.append(el('p','Application status: '+rows[0].status),el('p',rows[0].decision_note||'An administrator will review your qualifications.'));return;}
 const f=el('form');field(f,'name','Your name');field(f,'qualifications','Arabic expertise, dialects, qualifications and relevant experience','textarea');f.append(el('button','Submit expert application'));f.onsubmit=e=>{e.preventDefault();action(async()=>{const d=Object.fromEntries(new FormData(f));await rpc('apply_as_expert',{p_name:d.name,p_qualifications:d.qualifications});message('Application sent. Admin approval is required.');await render();});};content.append(f);return;
 }
 if(view==='expert'||view==='admin'){
 if(!(view==='admin'?identity.admin:identity.expert)){content.append(el('p',view==='admin'?'Administrator access required.':'Trusted expert access required. Apply using Become an expert.'));return;}
 if(view==='admin'){
 content.append(el('h2','Expert onboarding & access'));const apps=await pagedRows('rest/v1/expert_applications?select=*&order=created_at.asc,user_id','applications');for(const a of apps){const c=el('article');c.append(el('h3',a.name+' · '+a.status),el('p',a.qualifications),el('p',a.user_id));const note=noteInput(c);for(const [label,d] of [['Approve expert','approved'],['Reject application','rejected'],['Suspend access','suspended']])button(c,label,async()=>{await rpc('manage_expert',{p_user_id:a.user_id,p_decision:d,p_note:note.value});message('Expert access updated.');await render();});content.append(c);}
 }
 content.append(el('h2',view==='admin'?'Manage submissions':'Expert review queue'));const rows=await pagedRows('rest/v1/translation_submissions?select=*&'+(view==='expert'?'status=eq.pending&':'')+'order=created_at.asc,id',view);
 for(const r of rows){const c=el('article');c.append(el('h3',r.payload.root+' · '+r.payload.lemma),el('p',r.payload.translation),el('p','Status: '+r.status));
 if(Number.isInteger(r.payload.formNumber))c.append(el('p','Verb form: '+r.payload.formNumber));
 c.append(el('h4','Source evidence'),el('p',r.payload.evidence));
 if(typeof r.payload.headwordEvidence==='string')c.append(el('h4','Printed headword'),el('p',r.payload.headwordEvidence));
 if(typeof r.payload.extractionNotes==='string'&&r.payload.extractionNotes)c.append(el('h4','Extraction notes — check before approval'),el('p',r.payload.extractionNotes));
 if(r.payload.sourceOccurrence)c.append(el('p','A related quotation or reading exists for this spelling. Check whether this is a distinct meaning or a duplicate suggestion.'));
 if(Array.isArray(r.payload.extractionWarnings))for(const warning of r.payload.extractionWarnings)if(typeof warning?.reason==='string')c.append(el('p','Needs review: '+warning.reason));
 const details=el('details');details.append(el('summary','Full submission details'),el('pre',JSON.stringify(r.payload,null,2)));c.append(details);if(r.submitter_id===identity.userID)c.append(el('p','Another expert must review your submission.'));else{const note=noteInput(c);for(const [label,d] of [['Approve & publish','approved'],['Reject','rejected'],...(identity.admin?[['Unpublish','withdrawn']]:[])])button(c,label,async()=>{await rpc('review_translation',{p_id:r.id,p_version:r.version,p_decision:d,p_note:note.value});message('Decision saved.');await render();});}content.append(c);}if(!rows.length)content.append(el('p','The review queue is empty.'));
 if(view==='admin'){content.append(el('h2','Audit history'));for(const a of await request('rest/v1/review_audit?select=*&order=created_at.desc&limit=100'))content.append(el('p',a.created_at+' · '+a.action+' · '+a.target_id+' · '+JSON.stringify(a.details)));}
 }
}
$('#auth').onsubmit=e=>{e.preventDefault();const mode=e.submitter.value;action(async()=>{const d=Object.fromEntries(new FormData(e.target));const r=await request(mode==='signup'?'auth/v1/signup':'auth/v1/token?grant_type=password',d,false);e.target.password.value='';if(r.access_token){save(r);await account();await render();message('Signed in.');}else message('Check your email to confirm your account, then sign in here.');});};
$('#logout').onclick=()=>action(async()=>{try{await request('auth/v1/logout',{});}finally{save(null);identity={};await account();await render();message('Signed out.');}});
for(const b of document.querySelectorAll('[data-view]'))b.onclick=()=>action(async()=>{view=b.dataset.view;offsets[view]=0;await render();message('');});
try{const r=await fetch('../config/feedback-config.json');if(!r.ok)throw Error('Configuration unavailable.');config=await r.json();try{await account();}catch(e){save(null);await account();message(e.message);}await render();}catch(e){message(e.message);}
