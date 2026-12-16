#!/usr/bin/env python3
"""Extract queued PDF pages and submit through the same authenticated learner RPC.
No service key, role-grant capability or publication endpoint is used here.
"""
import argparse,json,os,signal,sqlite3,sys,time,uuid,urllib.request,urllib.error
from pathlib import Path
from agent import Store,AgentError,REPO,atomic_json

class ReviewSync:
 def __init__(self,store):
  self.store=store;self.config=json.loads((REPO/'config/feedback-config.json').read_text());self.path=store.state/'review-session.json'
  self.session=json.loads(self.path.read_text()) if self.path.exists() else None
  store.db.execute('create table if not exists review_receipts(submission_id text primary key,candidate_id text not null,received_at text not null default current_timestamp)')
  store.db.execute('create table if not exists review_candidate_formats(candidate_id text primary key references candidates(id),format integer not null check(format in (1,2)))')
  store.db.execute('create table if not exists review_settings(key text primary key,value text not null)')
  with store.db:
   if not store.db.execute("select 1 from review_settings where key='candidate-formats-initialized'").fetchone():
    store.db.execute('insert or ignore into review_candidate_formats select id,1 from candidates')
    store.db.execute("insert into review_settings values('candidate-formats-initialized','2')")
 def request(self,path,body=None,token=None):
  h={'apikey':self.config['publishableKey'],'Content-Type':'application/json'}
  if token:h['Authorization']='Bearer '+token
  req=urllib.request.Request(self.config['projectURL']+'/'+path,data=None if body is None else json.dumps(body,ensure_ascii=False).encode(),headers=h)
  try:
   with urllib.request.urlopen(req,timeout=40) as r:return json.load(r)
  except urllib.error.HTTPError as e:
   raise AgentError(f'Review service HTTP {e.code}: '+e.read().decode()[:500]) from e
 def token(self):
  if self.session and self.session.get('expires_at',0)>time.time()+60:return self.session['access_token']
  if self.session:s=self.request('auth/v1/token?grant_type=refresh_token',{'refresh_token':self.session['refresh_token']})
  else:s=self.request('auth/v1/signup',{})
  self.session={'access_token':s['access_token'],'refresh_token':s['refresh_token'],'expires_at':time.time()+s['expires_in'],'user_id':s['user']['id']}
  atomic_json(self.path,self.session);os.chmod(self.path,0o600)
  return self.session['access_token']
 def sync(self):
  sent=0
  for row in self.store.db.execute("select * from candidates where decision!='rejected' order by id"):
   data=json.loads(row['payload']);source=self.store.source(row['source_id'])
   for sense in data['senses']:
    payload=dict(root=data['root'],lemma=data['lemma'],translation=sense['gloss'],language='en',
     evidence=f"{source['title']}; PDF page {sense['evidencePage']}; SHA256 {source['sha256']}; "+sense['evidenceQuote'],
     formNumber=data['formNumber'],transliteration=data['transliteration'],vowelClass=data['vowelClass'],
     metadata=sense['tags'],sourceSHA256=source['sha256'],pdfPage=sense['evidencePage'],candidateID=row['id'])
    with self.store.db:self.store.db.execute('insert or ignore into review_candidate_formats values(?,2)',(row['id'],))
    version=self.store.db.execute('select format from review_candidate_formats where candidate_id=?',(row['id'],)).fetchone()[0]
    if version==2:
     payload.update(headwordEvidence=data['headwordQuote'],extractionNotes=data['notes'])
     relation=self.store.db.execute('select related_candidate_id,reason from candidate_relations where candidate_id=?',(row['id'],)).fetchone()
     if relation:payload['sourceOccurrence']={'relatedCandidateID':relation[0],'reason':relation[1]}
     warnings=self.store.db.execute('select field,proposal,reason from candidate_warnings where candidate_id=?',(row['id'],)).fetchall()
     if warnings:payload['extractionWarnings']=[{'field':w[0],'proposal':json.loads(w[1]),'reason':w[2]} for w in warnings]
    sid=str(uuid.uuid5(uuid.NAMESPACE_URL,self.config['projectURL']+row['id']+json.dumps(payload,sort_keys=True,ensure_ascii=False)))
    if self.store.db.execute('select 1 from review_receipts where submission_id=?',(sid,)).fetchone():continue
    result=self.request('rest/v1/rpc/submit_translation',{'p_id':sid,'p_payload':payload},self.token())
    if result!=sid:raise AgentError('Review receipt does not match submission')
    with self.store.db:self.store.db.execute('insert or ignore into review_receipts(submission_id,candidate_id) values(?,?)',(sid,row['id']))
    sent+=1
  print(json.dumps({'submittedForExpertReview':sent}),flush=True)

STOP_REQUESTED=False
def request_stop(signum,frame):
 global STOP_REQUESTED
 STOP_REQUESTED=True
 print(json.dumps({"stoppingAfterCurrentPage":True}),flush=True)

def main():
 signal.signal(signal.SIGTERM,request_stop)
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--state',type=Path,default=REPO/'.content-agent');p.add_argument('--extract',action='store_true');p.add_argument('--max-pages',type=int,default=941);p.add_argument('--identity',action='store_true');a=p.parse_args()
 store=Store(a.state);sync=ReviewSync(store)
 if a.identity:
  sync.token();print(json.dumps({'userID':sync.session['user_id']}));return
 sync.sync()
 if a.extract:
  errors=0
  for _ in range(a.max_pages):
   if STOP_REQUESTED:break
   if not store.db.execute("select 1 from jobs where status in ('queued','running') limit 1").fetchone():break
   try:store.run(1,timeout=300);sync.sync();errors=0
   except Exception as e:
    print(json.dumps({'workerError':str(e)}),flush=True);errors+=1
    if errors>=3:raise AgentError('Stopped after three failures; inspect the log and resume after resolving the error')
if __name__=='__main__':
 try:main()
 except Exception as e:print(str(e),file=sys.stderr);sys.exit(1)
