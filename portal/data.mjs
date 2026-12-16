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

// Email confirmation is followed by an ordinary password sign-in. Never turn
// fragment values into a trusted session, and remove returned credentials.
export function authReturn(href){
 const url=new URL(href),fragment=new URLSearchParams(url.hash.slice(1));
 if(!['access_token','refresh_token','error','error_code','error_description'].some(key=>fragment.has(key)))return null;
 const failed=['error','error_code','error_description'].some(key=>fragment.has(key));
 url.hash='';
 return {cleanURL:url.href,message:failed?'This email link could not be completed. Try signing in or contact support.':'Email link returned. Sign in with your confirmed email to continue.'};
}
