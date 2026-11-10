export const normalizeRoot = text => String(text).normalize('NFKC').replace(/[\u0610-\u061a\u064b-\u0653\u0656-\u065f\u0670\u06d6-\u06ed\u0640\u00b7\p{White_Space}]/gu,'');
export const isRootInput = text => [...text].length===3 && /^[ءابتثجحخدذرزسشصضطظعغفقكلمنهويأإؤئآى]+$/u.test(text);
export class RootSearchIndex {
 constructor(entries){
  this.entries=entries;this.keys=new Map();
  for(const entry of entries)for(const alias of [entry.id,...(entry.aliases??[])]){
   const key=normalizeRoot(alias);if(!this.keys.has(key))this.keys.set(key,new Set());this.keys.get(key).add(entry.id);
  }
 }
 lookup(query){const ids=this.keys.get(normalizeRoot(query));return ids?.size===1?this.entries.find(e=>ids.has(e.id)):undefined;}
 suggestions(query,limit=3){const key=normalizeRoot(query);if(!key)return [];const ids=new Set();for(const [alias,matches]of this.keys)if(alias.startsWith(key))for(const id of matches)ids.add(id);return this.entries.filter(e=>ids.has(e.id)).slice(0,Math.max(0,limit));}
}
