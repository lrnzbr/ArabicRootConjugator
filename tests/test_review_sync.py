import sys,unittest,copy
from pathlib import Path
from unittest.mock import patch
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools/content_agent'))
from review_worker import ReviewSync
from agent import AgentError
import test_content_agent as fixtures

class ReviewSyncTests(unittest.TestCase):
 def setUp(self):
  fixture=fixtures.ContentAgentTests();fixture.setUp();self.addCleanup(fixture.doCleanups)
  fixture.complete();self.store=fixture.store;self.remote={};self.calls=[]
  self.sync=ReviewSync(self.store);self.sync.token=lambda:'synthetic-session-token'
 def request(self,path,body=None,token=None):
  self.calls.append((path,copy.deepcopy(body)))
  sid=body['p_id']
  if sid in self.remote:self.assertEqual(self.remote[sid],body['p_payload'])
  self.remote[sid]=copy.deepcopy(body['p_payload'])
  return sid
 def test_sync_uses_learner_api_with_source_and_no_review_privileges(self):
  with patch.object(self.sync,'request',side_effect=self.request):self.sync.sync();self.sync.sync()
  self.assertEqual(len(self.calls),1)
  path,body=self.calls[0];self.assertEqual(path,'rest/v1/rpc/submit_translation')
  self.assertIn('PDF page 1',body['p_payload']['evidence'])
  self.assertEqual(body['p_payload']['sourceSHA256'],'a'*64)
  self.assertNotIn('approved',body['p_payload'])
  self.assertEqual(self.store.db.execute('select count(*) from review_receipts').fetchone()[0],1)
 def test_ambiguous_timeout_replays_same_id_and_content(self):
  first=True
  def commit_then_timeout(*args):
   nonlocal first
   result=self.request(*args)
   if first:first=False;raise TimeoutError('Synthetic lost response')
   return result
  with patch.object(self.sync,'request',side_effect=commit_then_timeout):
   with self.assertRaises(TimeoutError):self.sync.sync()
   self.assertEqual(self.store.db.execute('select count(*) from review_receipts').fetchone()[0],0)
   self.sync.sync()
  self.assertEqual(len(self.remote),1);self.assertEqual(self.calls[0],self.calls[1])
 def test_new_candidates_include_context_without_changing_legacy_payloads(self):
  e=fixtures.entry();e.update(root='جلس',lemma='جلس',transliteration='jalasa',headwordQuote='جلس jalasa i to sit',vowelClass={'perfect':'a','imperfect':'i'},notes='Synthetic uncertainty for expert review')
  e['senses'][0].update(gloss='to sit',evidenceQuote='to sit')
  with self.store.db:self.store.db.execute('update pages set text=text||? where page=1',(' '+e['headwordQuote'],))
  job=self.store.db.execute('select * from jobs limit 1').fetchone();self.store.finish(job,{'entries':[e],'skipped':[]})
  with patch.object(self.sync,'request',side_effect=self.request):self.sync.sync()
  payloads=[body['p_payload'] for path,body in self.calls]
  legacy=next(p for p in payloads if p['root']=='درس');new=next(p for p in payloads if p['root']=='جلس')
  self.assertNotIn('headwordEvidence',legacy)
  self.assertEqual(new['headwordEvidence'],e['headwordQuote']);self.assertEqual(new['extractionNotes'],e['notes'])
  again=ReviewSync(self.store);again.token=lambda:'synthetic-session-token'
  with patch.object(again,'request') as request:again.sync();request.assert_not_called()

 def test_wrong_receipt_is_not_recorded(self):
  with patch.object(self.sync,'request',return_value='wrong-id'):
   with self.assertRaises(AgentError):self.sync.sync()
  self.assertEqual(self.store.db.execute('select count(*) from review_receipts').fetchone()[0],0)
 def test_local_rejection_does_not_retract_or_republish_server_content(self):
  with self.store.db:self.store.db.execute("update candidates set decision='rejected'")
  with patch.object(self.sync,'request') as request:self.sync.sync();request.assert_not_called()

if __name__=='__main__':unittest.main()
