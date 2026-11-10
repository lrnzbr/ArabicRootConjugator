import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {normalizeRoot,isRootInput,RootSearchIndex} from '../prototype/root-search.mjs';
const cases=JSON.parse(readFileSync('tests/fixtures/root-input-cases.json','utf8'));
for(const c of cases){assert.equal(normalizeRoot(c.input),c.normalized,c.input);assert.equal(isRootInput(c.normalized),c.valid,c.input);}
const entries=JSON.parse(readFileSync('data/pilot/preview-data.json','utf8'));
const index=new RootSearchIndex(entries);
assert.equal(index.lookup(' كَـتَبَ ')?.id,'كتب');
assert.equal(index.lookup('أَكَلَ')?.id,'ءكل');
assert.equal(index.lookup('اكل'),undefined);assert.equal(index.lookup('إكل'),undefined);
assert.equal(index.lookup('رمى'),undefined);assert.equal(index.lookup('رَمِي')?.id,'رمي');
assert.equal(index.lookup('لتب'),undefined);
assert.deepEqual(index.suggestions('أ').map(e=>e.id),['ءكل']);assert.deepEqual(index.suggestions('ك').map(e=>e.id),['كتب']);
assert.deepEqual(index.suggestions(''),[]);assert.deepEqual(index.suggestions('ك',0),[]);
entries[0].aliases.push('أكل');assert.equal(new RootSearchIndex(entries).lookup('أكل'),undefined);
console.log(`PASS: ${cases.length*2+12} JavaScript root normalization, alias, identity and suggestion checks`);
