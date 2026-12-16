#!/usr/bin/env python3
"""Local-only portal QA against real PostgreSQL/RLS and synthetic Auth identities.
Does not contact Supabase, send email, or serve private repository files.
"""
import argparse,base64,json,os,signal,subprocess,time,uuid
from pathlib import Path
from http.server import ThreadingHTTPServer,BaseHTTPRequestHandler
from urllib.parse import urlparse,parse_qs
REPO=Path(__file__).resolve().parents[2]
PASSWORD='local-review-only'
USERS={name+'@review.test':str(uuid.uuid5(uuid.NAMESPACE_URL,'awzaan-review-qa:'+name)) for name in ['admin','expert','learner','other']}
RPCS={
 'review_identity':[], 'apply_as_expert':[('p_name','text'),('p_qualifications','text')],
 'submit_translation':[('p_id','uuid'),('p_payload','jsonb')],
 'review_translation':[('p_id','uuid'),('p_version','integer'),('p_decision','text'),('p_note','text')],
 'manage_expert':[('p_user_id','uuid'),('p_decision','text'),('p_note','text')],
 'search_published_translations':[('p_query','text'),('p_offset','integer'),('p_limit','integer')]
}
TABLES={'expert_applications','translation_submissions','published_translations','review_audit'}
COLUMNS={'user_id','submitter_id','status','created_at','published_at','id','submission_id'}
def literal(value):return "'"+str(value).replace("'","''")+"'"

def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--port',type=int,default=8768);a=p.parse_args()
 container='awzaan-portal-qa-'+str(os.getpid())
 def sql(query,user=None,role=None):
  if role:query='set role '+role+';'+query
  elif user:query="set role authenticated;set request.jwt.claim.sub="+literal(user)+';'+query
  r=subprocess.run(['docker','exec','-i',container,'psql','-U','postgres','-Atq','-v','ON_ERROR_STOP=1'],input=query,text=True,capture_output=True)
  if r.returncode:raise ValueError(r.stderr.strip())
  return r.stdout.strip()
 class Handler(BaseHTTPRequestHandler):
  def log_message(self,*args):pass
  def reply(self,data,status=200,mime='application/json'):
   raw=data if isinstance(data,bytes) else json.dumps(data,ensure_ascii=False).encode()
   self.send_response(status);self.send_header('Content-Type',mime);self.send_header('Cache-Control','no-store');self.send_header('Content-Length',str(len(raw)));self.end_headers();self.wfile.write(raw)
  def identity(self):
   token=self.headers.get('Authorization','').removeprefix('Bearer qa-')
   return token if token in USERS.values() else None
  def do_GET(self):
   try:
    u=urlparse(self.path);params=parse_qs(u.query)
    if u.path=='/qa/state':return self.reply(json.loads(sql("select coalesce(jsonb_agg(t),'[]'::jsonb) from (select payload->>'translation' as translation,count(*) as count from public.translation_submissions group by payload->>'translation') t;")))
    if u.path=='/config/feedback-config.json':return self.reply({'schemaVersion':1,'projectURL':f'http://127.0.0.1:{self.server.server_port}','publishableKey':'qa-local-only'})
    if u.path in ['/','/portal/','/portal/index.html']:
     html=(REPO/'portal/index.html').read_text().replace('<main>','<main><p><strong>LOCAL QA · disposable database · synthetic accounts only</strong></p>')
     return self.reply(html.encode(),mime='text/html; charset=utf-8')
    if u.path in ['/portal/app.mjs','/portal/data.mjs','/portal/submission.mjs','/portal/style.css']:
     return self.reply((REPO/u.path.lstrip('/')).read_bytes(),mime='text/css' if u.path.endswith('.css') else 'text/javascript')
    table=u.path.removeprefix('/rest/v1/')
    if table not in TABLES:return self.reply({'message':'Not found'},404)
    where=[]
    for key,values in params.items():
     if key in {'select','order','limit','offset'}:continue
     if key not in COLUMNS or not values[0].startswith('eq.'):raise ValueError('Unsupported QA filter')
     where.append(key+'='+literal(values[0][3:]))
    order=params.get('order',['created_at.asc'])[0];parts=[]
    for item in order.split(','):
     pieces=item.split('.');column=pieces[0];direction=pieces[1] if len(pieces)>1 else 'asc'
     if column not in COLUMNS or direction not in ['asc','desc']:raise ValueError('Invalid order')
     parts.append(column+' '+direction)
    limit=min(1000,max(1,int(params.get('limit',['100'])[0])));offset=max(0,int(params.get('offset',['0'])[0]))
    query='select coalesce(jsonb_agg(t),\'[]\'::jsonb) from (select * from public.'+table+(' where '+' and '.join(where) if where else '')+' order by '+','.join(parts)+f' limit {limit} offset {offset}) t;'
    uid=self.identity();return self.reply(json.loads(sql(query,user=uid,role=None if uid else 'anon')))
   except Exception as e:self.reply({'message':str(e)},400)
  def do_POST(self):
   try:
    length=int(self.headers.get('Content-Length','0'))
    if length>40000:raise ValueError('Request too large')
    body=json.loads(self.rfile.read(length) or b'{}');u=urlparse(self.path)
    if u.path=='/qa/fail-next-submission-response':
     self.server.fail_next_submission=True;return self.reply({'armed':True})
    if u.path=='/auth/v1/signup':
     email=body['email'];uid=USERS.get(email)
     if uid is None:
      uid=str(uuid.uuid5(uuid.NAMESPACE_URL,'awzaan-review-qa:'+email));USERS[email]=uid
      sql('insert into auth.users values('+literal(uid)+','+literal(email)+',null,false);')
     return self.reply({'message':'Local QA: confirm with /qa/confirm; no email was sent'})
    if u.path=='/qa/confirm':
     uid=USERS[body['email']];sql('update auth.users set email_confirmed_at=now() where id='+literal(uid)+';');return self.reply({'confirmed':True})
    if u.path=='/auth/v1/logout':return self.reply(None)
    if u.path=='/auth/v1/token':
     if body.get('refresh_token'):
      uid=body['refresh_token'].removeprefix('qa-refresh-')
      if uid not in USERS.values():raise ValueError('Invalid synthetic session')
     else:
      if body.get('password')!=PASSWORD:raise ValueError('Use the local QA password only')
      uid=USERS[body['email']]
      if sql('select email_confirmed_at is not null from auth.users where id='+literal(uid)+';')!='t':raise ValueError('Confirm the local QA account first')
     return self.reply({'access_token':'qa-'+uid,'refresh_token':'qa-refresh-'+uid,'expires_in':3600})
    name=u.path.removeprefix('/rest/v1/rpc/')
    if name not in RPCS:raise ValueError('Unsupported QA RPC')
    if set(body)!=set(k for k,t in RPCS[name]):raise ValueError('Unexpected RPC fields')
    packed=base64.b64encode(json.dumps(body,ensure_ascii=False).encode()).decode()
    expr="convert_from(decode('"+packed+"','base64'),'UTF8')::jsonb"
    args=[]
    for key,typ in RPCS[name]:
     args.append('('+expr+('->' if typ=='jsonb' else '->>')+literal(key)+')::'+typ)
    uid=self.identity()
    if name=='search_published_translations':
     query='select coalesce(jsonb_agg(t),\'[]\'::jsonb) from public.'+name+'('+','.join(args)+') t;'
    else:query='select to_jsonb(public.'+name+'('+','.join(args)+'));'
    result=sql(query,user=uid,role=None if uid else 'anon')
    if name=='submit_translation' and getattr(self.server,'fail_next_submission',False):
     self.server.fail_next_submission=False;return self.reply({'message':'Synthetic response loss after commit'},500)
    return self.reply(json.loads(result) if result else None)
   except Exception as e:self.reply({'message':str(e)},400)
 try:
  subprocess.run(['docker','run','--rm','--name',container,'--network','none','--memory','256m','-e','POSTGRES_HOST_AUTH_METHOD=trust','-d','postgres:17'],check=True,capture_output=True)
  for _ in range(80):
   if subprocess.run(['docker','exec',container,'pg_isready','-h','127.0.0.1','-U','postgres'],capture_output=True).returncode==0:break
   time.sleep(.25)
  else:raise RuntimeError('QA PostgreSQL did not become ready')
  sql("create role anon;create role authenticated;create schema auth;create table auth.users(id uuid primary key,email text,email_confirmed_at timestamptz,is_anonymous boolean);create function auth.uid() returns uuid language sql as $$ select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid $$;grant usage on schema auth to authenticated;grant execute on function auth.uid() to authenticated;")
  for email,uid in USERS.items():sql('insert into auth.users values('+literal(uid)+','+literal(email)+',now(),false);')
  sql((REPO/'backend/review_schema.sql').read_text());sql((REPO/'backend/review_search.sql').read_text());sql((REPO/'backend/review_hardening.sql').read_text())
  sql('insert into review_private.members(user_id,role) values('+literal(USERS['admin@review.test'])+",'admin');")
  server=ThreadingHTTPServer(('127.0.0.1',a.port),Handler)
  def stop(signum,frame):raise KeyboardInterrupt()
  signal.signal(signal.SIGTERM,stop)
  print(json.dumps({'url':f'http://127.0.0.1:{a.port}/portal/','accounts':list(USERS),'password':PASSWORD,'database':container,'productionConnected':False}),flush=True)
  server.serve_forever()
 except KeyboardInterrupt:pass
 finally:subprocess.run(['docker','stop',container],capture_output=True)
if __name__=='__main__':main()
