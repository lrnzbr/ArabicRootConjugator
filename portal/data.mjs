export const pageSize=50;
export function pageQuery(path,offset=0){
 if(!Number.isSafeInteger(offset)||offset<0)throw Error('Invalid page offset.');
 return path+(path.includes('?')?'&':'?')+`limit=${pageSize+1}&offset=${offset}`;
}
export function splitPage(rows){
 if(!Array.isArray(rows))throw Error('Unexpected page response.');
 return {rows:rows.slice(0,pageSize),hasNext:rows.length>pageSize};
}
export function readSession(storage){
 try{
 const s=JSON.parse(storage.getItem('awzaan.review.session')||'null');
 if(s&&typeof s.access_token==='string'&&typeof s.refresh_token==='string'&&Number.isFinite(s.expires_at))return s;
 }catch{}
 return null;
}
