"""Run only against the disposable container created by check-feedback-db.sh."""
import concurrent.futures
import subprocess
import sys

container = sys.argv[1]
if not container.startswith('juthoor-feedback-check-'):
    raise SystemExit('Refusing a container outside the isolated test namespace')

def sql(text):
    return subprocess.run(['docker', 'exec', '-i', container, 'psql', '-U', 'postgres', '-v', 'ON_ERROR_STOP=1', '-At'], input=text, text=True, capture_output=True)

context = """'{"datasetVersion":"test","root":"كتب","lexemeID":"l","senseID":"s","senseRevision":1,"target":"sense","displayedText":"text"}'"""
identity = "set local role authenticated; set local request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';"
setup = sql(f"""begin; {identity}
do $$ begin for i in 1..19 loop
perform public.submit_feedback(('bbbbbbbb-bbbb-bbbb-bbbb-'||lpad(i::text,12,'0'))::uuid,{context},'meaning','Quota fixture','','2026-10-19T18:00:00Z');
end loop; end; $$; commit;""")
if setup.returncode:
    raise SystemExit(setup.stderr)

def race(suffix):
    return sql(f"""begin; {identity}
select public.submit_feedback('cccccccc-cccc-cccc-cccc-{suffix:012d}',{context},'meaning','Concurrent quota fixture','','2026-10-19T18:00:00Z');
select pg_sleep(0.2); commit;""")

with concurrent.futures.ThreadPoolExecutor(max_workers=2) as pool:
    results = list(pool.map(race, [1, 2]))
assert sum(r.returncode == 0 for r in results) == 1, [(r.returncode, r.stderr) for r in results]
assert any('Daily report limit reached' in r.stderr for r in results), [r.stderr for r in results]
count = sql(f'begin; {identity} select count(*) from public.feedback_reports; commit;')
assert count.returncode == 0 and '20' in count.stdout.splitlines(), count.stdout + count.stderr
print('PASS: simultaneous submissions cannot exceed the serialized daily quota')
