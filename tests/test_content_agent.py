import copy
import importlib.util
import json
from pathlib import Path
import sqlite3
import sys
import tempfile
import unittest
from unittest.mock import patch

REPO = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("content_agent", REPO / "tools/content_agent/agent.py")
agent = importlib.util.module_from_spec(spec)
spec.loader.exec_module(agent)
ROOT = "\u062f\u0631\u0633"


def entry():
    return dict(root=ROOT, lemma=ROOT, transliteration="darasa", formNumber=1,
        headwordQuote=ROOT+" darasa u to study (colloq.)", vowelClass=dict(perfect="a",imperfect="u"),
        senses=[dict(gloss="to study", evidencePage=1,evidenceQuote="to study",tags=[])],notes="Test-only extraction")


class ContentAgentTests(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.store=agent.Store(Path(self.temp.name)/"state")
        self.addCleanup(self.store.db.close)
        self.source="source:pdf:"+"a"*64
        with self.store.db:
            self.store.db.execute("insert into sources values(?,?,?,?,?,?,?)",(self.source,"a"*64,"/not/a/real.pdf","Test fixture","unresolved",2,agent.now()))
            for n in [1,2]:
                text=entry()["headwordQuote"]
                self.store.db.execute("insert into pages values(?,?,?,?,?)",(self.source,n,str(n),text,agent.digest(text)))

    def complete(self, value=None):
        self.store.enqueue(self.source,[1])
        job=self.store.db.execute("select * from jobs").fetchone()
        return self.store.finish(job,dict(entries=[value or entry()],skipped=[]))

    def test_coverage_does_not_count_legacy_jobs_or_hide_unqueued_pages(self):
        self.complete()
        with self.store.db:
            self.store.db.execute("insert into jobs(id,source_id,page,prompt_version,status) values(?,?,?,?,?)",
                                  ('legacy-job', self.source, 2, 'old-prompt', 'completed'))
        report=self.store.coverage();source=report['sources'][0]
        self.assertEqual(source['currentPromptPages']['completed'],1)
        self.assertEqual(source['missingPages'],[2])
        self.assertFalse(source['extractionPassFinished'])
        self.assertEqual(report['oldPromptJobCount'],1)
        self.assertEqual(source['distinctRoots'],1)
        self.assertEqual(report['localSubmissionReceiptCount'],0)

    def test_finished_pass_still_reports_quarantines_skips_and_failed_retries(self):
        bad=entry();bad['senses'][0]['evidenceQuote']='invented quotation'
        self.complete(bad);self.store.enqueue(self.source,[2])
        job=self.store.db.execute('select * from jobs where page=2').fetchone()
        self.store.finish(job,{'entries':[],'skipped':['Synthetic noun-only page']})
        report=self.store.coverage()['sources'][0]
        self.assertTrue(report['extractionPassFinished'])
        self.assertEqual(report['unresolvedPages'][0]['page'],1)
        self.assertEqual(report['skippedMaterial'],[{'page':2,'reasons':['Synthetic noun-only page']}])
        with self.store.db:self.store.db.execute("update jobs set status='failed',error='synthetic timeout' where page=2")
        report=self.store.coverage()['sources'][0]
        self.assertFalse(report['extractionPassFinished'])
        self.assertEqual(report['unresolvedPages'][1]['error'],'synthetic timeout')

    def test_queue_and_candidate_replay_are_idempotent(self):
        self.assertEqual(self.store.enqueue(self.source,[1,1]),1)
        self.assertEqual(self.store.enqueue(self.source,[1]),0)
        self.complete();self.complete()
        self.assertEqual(self.store.db.execute("select count(*) from candidates").fetchone()[0],1)

    def test_one_bad_entry_is_quarantined_not_silently_accepted(self):
        x=entry();x["senses"][0]["evidenceQuote"]="not in the source"
        result=self.complete(x)
        self.assertEqual(len(result["rejections"]),1)
        self.assertEqual(self.store.db.execute("select count(*) from candidates").fetchone()[0],0)

    def test_foreign_evidence_page_and_invented_lemma_fail(self):
        for change in [lambda x:x["senses"][0].update(evidencePage=99),lambda x:x.update(lemma="invented")]:
            x=entry();change(x)
            with self.assertRaises(agent.AgentError):agent.validate_entry(x,{1:entry()["headwordQuote"]},1)

    def test_noncanonical_root_invalid_vowels_and_unknown_fields_fail(self):
        for change in [lambda x:x.update(root="abc"),lambda x:x.update(vowelClass=dict(perfect="u",imperfect="a")),lambda x:x.update(review="approved")]:
            x=entry();change(x)
            with self.assertRaises(agent.AgentError):agent.validate_entry(x,{1:entry()["headwordQuote"]},1)

    def test_sourced_custom_dimensions_are_extensible(self):
        x=entry();x["senses"][0]["tags"]=[dict(termID="custom-domain:test",dimension="custom-domain",label="Test label",evidencePage=1,evidenceQuote="(colloq.)",confidence=0.8)]
        self.assertEqual(self.complete(x)["rejections"],[])

    def test_frequency_cannot_be_inferred_by_extractor(self):
        x=entry();x["senses"][0]["tags"]=[dict(termID="frequency:common",dimension="frequency",label="Common",evidencePage=1,evidenceQuote="to study",confidence=1)]
        self.assertIn("Frequency",self.complete(x)["rejections"][0]["reason"])

    def test_duplicate_sense_and_boolean_confidence_fail(self):
        x=entry();x["senses"]*=2
        self.assertTrue(self.complete(x)["rejections"])
        x=entry();x["senses"][0]["tags"]=[dict(termID="register:colloquial",dimension="register",label="Colloquial",evidencePage=1,evidenceQuote="(colloq.)",confidence=True)]
        self.assertTrue(self.complete(x)["rejections"])

    def test_pending_and_rejected_candidates_do_not_publish_by_default(self):
        self.complete()
        base=json.loads((REPO/'data/seed/lexicon.json').read_text())
        self.assertEqual(len(self.store.document(base)["roots"]),len(base["roots"]))
        draft=self.store.document(base,include_pending=True)
        self.assertEqual(len(draft["roots"]),len(base["roots"])+1)
        self.assertEqual(next(x for x in draft["lexemes"] if x["id"].startswith("lexeme:candidate:"))["review"]["status"],"needsReview")
        cid=self.store.db.execute("select id from candidates").fetchone()[0]
        self.store.review(cid,"rejected","fixture-reviewer","Test rejection")
        self.assertEqual(len(self.store.document(base,True)["roots"]),len(base["roots"]))

    def test_human_acceptance_needs_identity_and_does_not_approve_tags(self):
        x=entry();x["senses"][0]["tags"]=[dict(termID="register:colloquial",dimension="register",label="Colloquial",evidencePage=1,evidenceQuote="(colloq.)",confidence=0.8)]
        self.complete(x);cid=self.store.db.execute("select id from candidates").fetchone()[0]
        with self.assertRaises(agent.AgentError):self.store.review(cid,"accepted","","note")
        self.store.review(cid,"accepted","fixture-editor","Synthetic test approval")
        d=self.store.document(json.loads((REPO/'data/seed/lexicon.json').read_text()))
        self.assertEqual(next(l for l in d["lexemes"] if cid in l["id"])["review"]["status"],"approved")
        self.assertEqual(d["metadata"]["assertions"][0]["review"]["status"],"needsReview")

    def test_conflicting_rerun_cannot_overwrite_a_candidate(self):
        self.complete();x=entry();x["notes"]="Different extraction"
        self.assertIn("Conflicting",self.complete(x)["rejections"][0]["reason"])
        old=json.loads(self.store.db.execute("select payload from candidates").fetchone()[0])
        self.assertEqual(old["notes"],entry()["notes"])

    def test_export_validation_failure_keeps_existing_file(self):
        self.complete();out=Path(self.temp.name)/'output.json';out.write_text('KEEP')
        with patch.object(agent,'lexicon_tool',return_value=Path('/usr/bin/false')):
            with self.assertRaises(agent.AgentError):self.store.export(REPO/'data/seed/lexicon.json',out,True)
        self.assertEqual(out.read_text(),'KEEP')

    def test_invalid_metadata_package_does_not_enter_store(self):
        package=Path(self.temp.name)/'metadata.json';package.write_text(json.dumps({'schemaVersion':1,'terms':[],'assertions':[]}))
        with patch.object(agent,'lexicon_tool',return_value=Path('/usr/bin/false')):
            with self.assertRaises(agent.AgentError):self.store.add_metadata(package,REPO/'data/seed/lexicon.json')
        self.assertEqual(self.store.db.execute('select count(*) from metadata_packages').fetchone()[0],0)

    def test_interrupted_job_recovers_and_bad_source_fails_before_model(self):
        self.store.enqueue(self.source,[1])
        with self.store.db:self.store.db.execute("update jobs set status='running'")
        with patch.object(agent,'codex_extract') as model:
            with self.assertRaises(agent.AgentError):self.store.run(1)
            model.assert_not_called()
        row=self.store.db.execute('select status,attempts from jobs').fetchone()
        self.assertEqual(tuple(row),('failed',1))

    def test_app_publication_restores_both_files_on_write_failure(self):
        fake_repo=Path(self.temp.name)/'repo'
        a=fake_repo/'ArabicRootTranslator/ArabicRootTranslator/roots.json'
        b=fake_repo/'prototype/preview-data.json'
        for path,content in [(a,b'original canonical'),(b,b'original projection')]:
            path.parent.mkdir(parents=True,exist_ok=True);path.write_bytes(content)
        def staged_export(base,staged,pending):
            staged.parent.mkdir(parents=True,exist_ok=True);staged.write_bytes(b'new canonical')
            staged.with_name('preview-data.json').write_bytes(b'new projection')
            return {'datasetVersion':'fixture'}
        real_write=agent.atomic_bytes
        failed=False
        def fail_once(path,content):
            nonlocal failed
            if path==b and not failed:failed=True;raise OSError('Synthetic disk failure')
            real_write(path,content)
        with patch.object(agent,'REPO',fake_repo),patch.object(self.store,'export',side_effect=staged_export),patch.object(agent,'atomic_bytes',side_effect=fail_once):
            with self.assertRaises(OSError):self.store.publish(Path('unused'),True)
        self.assertEqual(a.read_bytes(),b'original canonical')
        self.assertEqual(b.read_bytes(),b'original projection')

    def test_missing_transliteration_does_not_discard_sourced_meaning(self):
        x=entry();x['transliteration']=''
        self.assertEqual(self.complete(x)['rejections'],[])
        draft=self.store.document(json.loads((REPO/'data/seed/lexicon.json').read_text()),True)
        lexeme=next(l for l in draft['lexemes'] if 'candidate:' in l['id'])
        self.assertEqual(lexeme['transliteration'],'')

    def test_distinct_headword_occurrences_preserve_homographs_and_replay(self):
        original=entry();self.complete(original)
        second=entry();second['headwordQuote']=ROOT+' darasa u to learn';second['senses'][0]['gloss']='to learn';second['senses'][0]['evidenceQuote']='to learn'
        with self.store.db:self.store.db.execute('update pages set text=text||? where page=1',(' '+second['headwordQuote'],))
        self.assertEqual(self.complete(second)['rejections'],[])
        self.assertEqual(self.complete(second)['rejections'],[])
        self.assertEqual(self.store.db.execute('select count(*) from candidates').fetchone()[0],2)
        self.assertEqual(self.store.db.execute('select count(*) from candidate_relations').fetchone()[0],1)
        glosses=[json.loads(r[0])['senses'][0]['gloss'] for r in self.store.db.execute('select payload from candidates')]
        self.assertCountEqual(glosses,['to study','to learn'])

    def test_unsupported_optional_vowels_preserve_word_without_regular_class(self):
        x=entry();x['vowelClass']={'perfect':'u','imperfect':'a'}
        self.assertEqual(self.complete(x)['rejections'],[])
        stored=json.loads(self.store.db.execute('select payload from candidates').fetchone()[0])
        self.assertIsNone(stored['vowelClass'])
        warning=self.store.db.execute('select field,proposal from candidate_warnings').fetchone()
        self.assertEqual(warning['field'],'vowelClass');self.assertEqual(json.loads(warning['proposal']),x['vowelClass'])
        self.assertEqual(x['vowelClass'],{'perfect':'u','imperfect':'a'})

    def test_json_and_page_ranges(self):
        self.assertEqual(agent.parse_pages('1,3-5'),[1,3,4,5])
        with self.assertRaises(agent.AgentError):agent.parse_pages('5-3')
        path=Path(self.temp.name)/'result.json';agent.atomic_json(path,{"value":ROOT})
        self.assertEqual(json.loads(path.read_text()),{"value":ROOT})


if __name__=='__main__':unittest.main()
