import copy
import csv
import hashlib
import importlib.util
import io
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

REPO = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('pilot_import', REPO/'scripts/import_wiktionary.py')
pilot = importlib.util.module_from_spec(spec)
spec.loader.exec_module(pilot)
PILOT = REPO/'data/pilot'

class PilotImportTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.manifest = json.loads((PILOT/'manifest.json').read_text())
        cls.document, cls.review, cls.credits = pilot.build(cls.manifest, PILOT/'raw')

    def spec_and_snapshot(self, key):
        spec = copy.deepcopy(next(s for s in self.manifest['entries'] if s['key']==key))
        snapshot = json.loads((PILOT/'raw'/f'{key}.json').read_text())
        return spec, snapshot

    def test_pilot_has_expected_scope(self):
        self.assertEqual((len(self.document['roots']),len(self.document['lexemes']),len(self.document['senses'])),(6,8,23))
        self.assertEqual(len(self.document['examples']),0)
        self.assertEqual(len(self.credits),11)
        self.assertEqual({c['title'] for c in self.credits},{e['title'] for e in self.manifest['entries']})

    def test_import_does_not_claim_editorial_approval(self):
        for name in ['roots','lexemes','senses','inflectedForms','formAvailability']:
            self.assertTrue(all(r['review']=={'status':'needsReview'} for r in self.document[name]))
        self.assertTrue(all(l['attestation']=='unverified' for l in self.document['lexemes']))
        self.assertTrue(all(a['status']=='unknown' for a in self.document['formAvailability']))
        self.assertTrue(all(s['variety']=='arabicUnspecified' for s in self.document['senses']))

    def test_absent_paradigms_are_explicitly_unrecorded(self):
        for f in self.document['inflectedForms']:
            self.assertEqual(f['origin'],'imported')
            if f['features']['aspect']=='perfect': self.assertEqual(f['status'],'available')
            else:
                self.assertEqual(f['status'],'notRecorded')
                self.assertEqual(f['variants'],[])
                self.assertIn('no surface inferred',f['reason'])

    def test_every_sense_has_licensed_pinned_attribution(self):
        sources = {s['id']:s for s in self.document['sources']}
        for sense in self.document['senses']:
            source = sources[sense['citations'][0]['sourceID']]
            self.assertEqual(source['reuseStatus'],'licensedWithConditions')
            self.assertEqual(source['licenseIdentifier'],'CC-BY-SA-4.0')
            self.assertIn('oldid='+source['snapshot'],source['url'])
            self.assertIn('Wiktionary contributors',source['attribution'])
        self.assertTrue(all('action=history' in c['historyURL'] for c in self.credits))

    def test_canonical_hamza_is_not_inferred_from_visible_spelling(self):
        root = next(r for r in self.document['roots'] if r['id']=='root:ءكل')
        self.assertEqual(root['consonants'],['ء','ك','ل'])
        self.assertEqual(root['aliases'],['أكل'])
        self.assertNotIn('root:اكل',[r['id'] for r in self.document['roots']])

    def test_qala_does_not_import_the_other_qyl_root(self):
        spec, snapshot = self.spec_and_snapshot('qwl-I')
        self.assertEqual(pilot.parse_snapshot(snapshot,spec)['root'],['ق','و','ل'])
        self.assertNotIn('root:قيل',[r['id'] for r in self.document['roots']])

    def test_missing_lemmas_are_queued_instead_of_generated(self):
        for key in ['mdd-I','wqy-I','hsb-I']:
            row=next(q for q in self.review['queue'] if q['entry']==key)
            self.assertIn('No single explicit vocalized lemma',row['reason'])
            self.assertIn('oldid=',row['sourceURL'])
            self.assertNotIn('lexeme:wiktionary:'+key,[l['id'] for l in self.document['lexemes']])

    def test_nested_sense_heading_is_not_a_meaning(self):
        nested=next(q for q in self.review['queue'] if q['entry']=='akl-I')
        self.assertEqual(nested['status'],'deferredSense')
        self.assertFalse(any(s['gloss'].endswith(':') for s in self.document['senses']))

    def test_usage_frames_and_labels_survive_adaptation(self):
        rmy=next(r for r in self.review['records'] if r['entry']=='rmy-I')
        self.assertEqual(rmy['upstreamArgumentFrames'],['acc<at whom> + :بِ<with what>'])
        self.assertNotIn('<at whom>',rmy['gloss'])
        alm=next(r for r in self.review['records'] if r['entry']=='alm-I')
        self.assertIn('transitive',alm['upstreamLabels'])
        self.assertTrue(all('upstreamHeadword' in r for r in self.review['records']))

    def test_unsupported_template_does_not_disappear(self):
        with self.assertRaisesRegex(pilot.ImportProblem,'Unsupported definition template'):
            pilot.render_gloss('to {{unknown-template|run}}')

    def test_unbalanced_markup_is_rejected(self):
        with self.assertRaises(pilot.ImportProblem): pilot.render_gloss('{{qualifier|unfinished')
        with self.assertRaises(pilot.ImportProblem): pilot.render_gloss('a <script>value</script>')

    def test_nested_safe_qualifier_renders_without_executing_templates(self):
        gloss, labels, _ = pilot.render_gloss('{{lb|ar|ditransitive}} to [[promise]] {{qualifier|someone {{m|ar|بِ}} something}}')
        self.assertEqual(gloss,'to promise (someone بِ something)')
        self.assertEqual(labels,['ditransitive'])

    def test_wrong_revision_or_root_cannot_be_imported(self):
        spec,snapshot=self.spec_and_snapshot('ktb-I')
        spec['revisionID']+=1
        with self.assertRaises(pilot.ImportProblem): pilot.parse_snapshot(snapshot,spec)
        spec,snapshot=self.spec_and_snapshot('ktb-I'); spec['expectedRoot']='علم'
        with self.assertRaises(pilot.ImportProblem): pilot.parse_snapshot(snapshot,spec)

    def test_snapshot_tampering_fails_entire_build(self):
        with tempfile.TemporaryDirectory() as folder:
            raw=Path(folder)/'raw'; shutil.copytree(PILOT/'raw',raw)
            (raw/'ktb-I.json').write_text('{}')
            with self.assertRaisesRegex(pilot.ImportProblem,'Snapshot hash mismatch'):
                pilot.build(self.manifest,raw)

    def test_unsafe_or_duplicate_keys_are_rejected(self):
        for key in ['../../escape','ktb-I']:
            manifest=copy.deepcopy(self.manifest); manifest['entries'][1]['key']=key
            with self.assertRaises(pilot.ImportProblem): pilot.build(manifest,PILOT/'raw')

    def test_capture_excludes_nouns_other_languages_and_quotes(self):
        text='''==Arabic==
{{ar-rootbox|ك ت ب}}
===Pronunciation===
{{ar-pr|كَتَبَ}}
===Verb===
{{ar-verb|I/a~u}}
# to [[write]]
#* A quotation that must never be packaged
===Noun===
# a book
==Egyptian Arabic==
===Verb===
# a dialect meaning
'''
        sha=hashlib.sha1(text.encode()).hexdigest()
        page={'pageid':1,'title':'كتب','revisions':[{'revid':2,'sha1':sha,'timestamp':'2026-01-01T00:00:00Z','slots':{'main':{'content':text}}}]}
        spec={'pageID':1,'title':'كتب','revisionID':2,'revisionSHA1':sha,'selector':{'etymology':'','verbOrdinal':1}}
        snapshot=pilot.snapshot_page(page,spec)
        self.assertEqual(snapshot['definitionLines'],['to [[write]]'])
        self.assertNotIn('quotation',json.dumps(snapshot))
        page['revisions'][0]['slots']['main']['content']+='tampered'
        with self.assertRaises(pilot.ImportProblem): pilot.snapshot_page(page,spec)

    def test_ids_are_stable_if_sense_order_changes(self):
        before={s['gloss']:s['id'] for s in self.document['senses']}
        with tempfile.TemporaryDirectory() as folder:
            raw=Path(folder)/'raw'; shutil.copytree(PILOT/'raw',raw)
            spec,snapshot=self.spec_and_snapshot('ktb-I'); snapshot['definitionLines'].reverse()
            payload=pilot.packed(snapshot); (raw/'ktb-I.json').write_bytes(payload)
            manifest=copy.deepcopy(self.manifest)
            next(e for e in manifest['entries'] if e['key']=='ktb-I')['snapshotSHA256']=pilot.digest(payload)
            after=pilot.build(manifest,raw)[0]
            self.assertEqual(before,{s['gloss']:s['id'] for s in after['senses']})

    def test_csv_cannot_execute_a_source_formula(self):
        with tempfile.TemporaryDirectory() as folder:
            raw=Path(folder)/'raw'; shutil.copytree(PILOT/'raw',raw)
            _,snapshot=self.spec_and_snapshot('ktb-I'); snapshot['definitionLines']=['=1+1']
            payload=pilot.packed(snapshot); (raw/'ktb-I.json').write_bytes(payload)
            manifest=copy.deepcopy(self.manifest)
            next(e for e in manifest['entries'] if e['key']=='ktb-I')['snapshotSHA256']=pilot.digest(payload)
            rows=list(csv.DictReader(io.StringIO(pilot.artifacts(manifest,raw)['review.csv'].decode())))
            self.assertEqual(next(r['gloss'] for r in rows if r['id'].startswith('sense:wiktionary:ktb-I:')),"'=1+1")

    def test_failed_validation_cannot_replace_an_existing_output(self):
        with tempfile.TemporaryDirectory() as folder:
            output=Path(folder); sentinel=output/'lexicon.json'; sentinel.write_bytes(b'keep existing data')
            result=subprocess.run([sys.executable,str(REPO/'scripts/import_wiktionary.py'),'build','--output',str(output),'--validator','/usr/bin/false'],capture_output=True)
            self.assertNotEqual(result.returncode,0)
            self.assertEqual(sentinel.read_bytes(),b'keep existing data')
            self.assertEqual(len(list(output.iterdir())),1)

    def test_rebuild_is_deterministic_and_license_is_pinned(self):
        self.assertEqual(pilot.artifacts(self.manifest,PILOT/'raw'),pilot.artifacts(self.manifest,PILOT/'raw'))
        self.assertEqual(pilot.digest((PILOT/'licenses/CC-BY-SA-4.0.txt').read_bytes()),self.manifest['licenseTextSHA256'])
        self.assertIn('application code',pilot.artifacts(self.manifest,PILOT/'raw')['NOTICE.md'].decode())

if __name__=='__main__': unittest.main()
