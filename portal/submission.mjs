export function submissionKey(project,userID){return 'awzaan.translation.pending:'+project+':'+userID;}
export function pendingSubmission(storage,key){
 const raw=storage.getItem(key);if(raw===null)return null;
 let d;try{d=JSON.parse(raw);}catch{throw Error('Your saved suggestion could not be read. It has not been overwritten.');}
 if(d?.schemaVersion!==1||!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(d.id)||!d.payload||['root','lemma','translation','language','evidence'].some(k=>typeof d.payload[k]!=='string'))throw Error('Your saved suggestion needs recovery. It has not been overwritten.');
 return d;
}
export function saveSubmission(storage,key,payload){
 const previous=pendingSubmission(storage,key);if(previous)return previous;
 const draft={schemaVersion:1,id:crypto.randomUUID(),payload:structuredClone(payload)};
 storage.setItem(key,JSON.stringify(draft));return draft;
}
export function confirmSubmission(storage,key,id){
 const draft=pendingSubmission(storage,key);
 if(draft&&draft.id===id)storage.removeItem(key);
}
