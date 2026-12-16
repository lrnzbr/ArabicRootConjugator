import {test} from 'node:test';
import assert from 'node:assert/strict';
import {pageSize,pageQuery,splitPage,readSession} from '../portal/data.mjs';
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
