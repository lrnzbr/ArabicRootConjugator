"""Exercise review permissions and publication on disposable PostgreSQL."""
import json,subprocess,time,os
from pathlib import Path
root=Path(__file__).resolve().parents[1];container='awzaan-review-'+str(os.getpid());checks=0
ids={name:f'00000000-0000-4000-8000-{i:012d}' for i,name in enumerate(['admin','expert','learner','other','agent'],1)}
def sql(query,ok=True,actor=None,role=None):
 global checks
 prefix=''
 if actor:prefix=f"set role authenticated; set request.jwt.claim.sub='{ids[actor]}';"
 elif role:prefix=f'set role {role};'
 r=subprocess.run(['docker','exec','-i',container,'psql','-U','postgres','-v','ON_ERROR_STOP=1','-Atq'],input=prefix+query,text=True,capture_output=True)
 assert (r.returncode==0)==ok,r.stderr or r.stdout
 checks+=1;return r.stdout.strip()
try:
 subprocess.run(['docker','run','--rm','--name',container,'--network','none','-e','POSTGRES_HOST_AUTH_METHOD=trust','-d','postgres:17'],check=True,capture_output=True)
 for _ in range(80):
  if subprocess.run(['docker','exec',container,'pg_isready','-h','127.0.0.1','-U','postgres'],capture_output=True).returncode==0:break
  time.sleep(.25)
 sql("create role anon;create role authenticated;create schema auth;create table auth.users(id uuid primary key,email_confirmed_at timestamptz,is_anonymous boolean);create function auth.uid() returns uuid language sql as $$ select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid $$;grant usage on schema auth to authenticated;grant execute on function auth.uid() to authenticated;")
 for k,v in ids.items():sql(f"insert into auth.users values('{v}',now(),false);")
 sql((root/'backend/review_schema.sql').read_text())
 sql((root/'backend/review_search.sql').read_text())
 sql((root/'backend/review_hardening.sql').read_text())
 assert sql("select count(*) from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.prosecdef;")=='0'
 sql("select public.review_identity();",role='anon',ok=False)
 sql("select review_private.review_identity();",role='anon',ok=False)
 sql(f"insert into review_private.members(user_id,role) values('{ids['admin']}','admin'),('{ids['agent']}','agent');")
 sql("select public.apply_as_expert('Test expert','Synthetic qualifications only');",actor='expert')
 sql(f"select public.manage_expert('{ids['expert']}','approved','Synthetic expert approval');",actor='learner',ok=False)
 sql(f"select public.manage_expert('{ids['expert']}','approved','Synthetic expert approval');",actor='admin')
 payload=json.dumps(dict(root='درس',lemma='درس',translation='fixture study',language='en',evidence='Synthetic test only'))
 submit=f"select public.submit_translation('11111111-1111-4111-8111-111111111111','{payload}'::jsonb);"
 sql(submit,actor='learner');sql(submit,actor='learner')
 assert sql('select count(*) from public.translation_submissions;',actor='learner')=='1'
 assert sql('select count(*) from public.translation_submissions;',actor='other')=='0'
 assert sql('select count(*) from public.published_translations;',role='anon')=='0'
 sql('select * from public.translation_submissions;',role='anon',ok=False)
 sql("insert into review_private.members values(auth.uid(),'admin',true,null,now());",actor='learner',ok=False)
 sql("update public.translation_submissions set status='approved';",actor='expert',ok=False)
 review="select public.review_translation('11111111-1111-4111-8111-111111111111',1,'approved','Verified synthetic fixture');"
 sql(review,actor='learner',ok=False);sql(review,actor='expert')
 assert sql('select count(*) from public.published_translations;',role='anon')=='1'
 assert sql("select count(*) from public.search_published_translations('fixture');",role='anon')=='1'
 assert sql("select count(*) from public.search_published_translations('missing');",role='anon')=='0'
 assert sql("select count(*) from public.search_published_translations('fixture',1);",role='anon')=='0'
 assert sql("select count(*) from public.search_published_translations('%');",role='anon')=='0'
 sql(review,actor='expert',ok=False)
 sql("select public.review_translation('11111111-1111-4111-8111-111111111111',2,'withdrawn','Withdraw synthetic fixture');",actor='expert',ok=False)
 sql("select public.review_translation('11111111-1111-4111-8111-111111111111',2,'withdrawn','Withdraw synthetic fixture');",actor='admin')
 assert sql('select count(*) from public.published_translations;',role='anon')=='0'
 sql(f"select public.manage_expert('{ids['expert']}','suspended','Suspend synthetic expert');",actor='admin')
 sql(review,actor='expert',ok=False)
 own=submit.replace('11111111-1111-4111-8111-111111111111','22222222-2222-4222-8222-222222222222')
 sql(own,actor='admin')
 sql(review.replace('11111111-1111-4111-8111-111111111111','22222222-2222-4222-8222-222222222222'),actor='admin',ok=False)
 sql(submit.replace('fixture study','conflicting retry'),actor='learner',ok=False)
 assert sql('select count(*) from public.review_audit;',actor='admin')=='4'
 sql('select * from public.review_audit;',role='anon',ok=False)
 # Two simultaneous decisions must never publish conflicting results.
 from concurrent.futures import ThreadPoolExecutor
 sql(f"select public.manage_expert('{ids['expert']}','approved','Restore synthetic reviewer');",actor='admin')
 concurrent_id='33333333-3333-4333-8333-333333333333'
 sql(submit.replace('11111111-1111-4111-8111-111111111111',concurrent_id),actor='learner')
 def raw(query,actor):
  prefix=f"set role authenticated; set request.jwt.claim.sub='{ids[actor]}';"
  return subprocess.run(['docker','exec','-i',container,'psql','-U','postgres','-v','ON_ERROR_STOP=1','-Atq'],input=prefix+query,text=True,capture_output=True)
 decisions=[f"select public.review_translation('{concurrent_id}',1,'{decision}','Concurrent fixture decision');" for decision in ['approved','rejected']]
 with ThreadPoolExecutor(2) as pool:results=list(pool.map(lambda pair:raw(*pair),zip(decisions,['expert','admin'])))
 assert sum(r.returncode==0 for r in results)==1, [r.stderr for r in results]
 checks+=1
 status=sql(f"select status from public.translation_submissions where id='{concurrent_id}';")
 assert sql(f"select count(*) from public.published_translations where submission_id='{concurrent_id}';")==('1' if status=='approved' else '0')
 assert sql(f"select count(*) from public.review_audit where target_id='{concurrent_id}';")=='1'
 sql(f"update auth.users set email_confirmed_at=null where id='{ids['expert']}';")
 assert sql("select public.review_identity()->>'expert';",actor='expert')=='false'
 sql(f"update auth.users set email_confirmed_at=now() where id='{ids['expert']}';")
 sql(review,actor='agent',ok=False)
 # Race the final daily submission slot; the advisory lock must allow only one.
 count=int(sql('select count(*) from public.translation_submissions;',actor='learner'))
 missing=99-count
 sql(f"do $$ begin for i in 1..{missing} loop perform public.submit_translation(md5('budget-fixture-'||i)::uuid,'{payload}'::jsonb); end loop; end $$;",actor='learner')
 attempts=[submit.replace('11111111-1111-4111-8111-111111111111',x) for x in ['44444444-4444-4444-8444-444444444444','55555555-5555-4555-8555-555555555555']]
 with ThreadPoolExecutor(2) as pool:results=list(pool.map(lambda q:raw(q,'learner'),attempts))
 assert sum(r.returncode==0 for r in results)==1, [r.stderr for r in results]
 checks+=1
 assert sql('select count(*) from public.translation_submissions;',actor='learner')=='100'
 print(f'PASS: {checks} review workflow checks (ownership, admin grants, revocation, idempotency, publication, self-review, stale decisions, audit)')
finally:subprocess.run(['docker','stop',container],capture_output=True)
