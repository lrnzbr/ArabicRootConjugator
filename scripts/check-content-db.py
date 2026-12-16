"""Real PostgreSQL constraints, import idempotency, filters and client isolation."""
import base64
import copy
import json
from pathlib import Path
import subprocess
import time
import os

repo = Path(__file__).resolve().parents[1]
container = f"awzaan-content-check-{os.getpid()}"
checks = 0
def sql(query, succeeds=True):
    global checks
    result = subprocess.run(["docker","exec","-i",container,"psql","-U","postgres","-v","ON_ERROR_STOP=1","-At"], input=query,text=True,capture_output=True)
    if (result.returncode == 0) != succeeds: raise AssertionError(result.stderr or result.stdout)
    checks += 1
    return result.stdout.strip()
def import_sql(document):
    encoded=base64.b64encode(json.dumps(document,ensure_ascii=False).encode()).decode()
    return "select lexicon_admin.import_document(convert_from(decode('"+encoded+"','base64'),'UTF8')::jsonb);"
try:
    subprocess.run(["docker","run","--rm","--name",container,"--network","none","--memory","256m","--cpus","1","-e","POSTGRES_HOST_AUTH_METHOD=trust","-d","postgres:17@sha256:2d2b8998d31037bf721cfdf764d76ba74171b4fab3431b7f72c27c56ddbdf9e3"],check=True,capture_output=True)
    for _ in range(80):
        ready=subprocess.run(["docker","exec",container,"pg_isready","-h","127.0.0.1","-U","postgres"],capture_output=True)
        if ready.returncode==0: break
        time.sleep(.25)
    else: raise RuntimeError("PostgreSQL did not become ready")
    sql("create role anon; create role authenticated; create role service_role;")
    sql((repo/"backend/content_schema.sql").read_text())
    d=json.loads((repo/"data/seed/lexicon.json").read_text());d['datasetVersion']='synthetic-metadata-test'
    d['metadata']={'schemaVersion':1,'terms':[{'id':'register:slang','dimension':'register','label':'Synthetic slang fixture'},{'id':'frequency:common','dimension':'frequency','label':'Common'}], 'assertions':[{'id':'metadata:fixture','targetKind':'sense','targetID':d['senses'][0]['id'],'termID':'register:slang','origin':'modelProposed','confidence':.8,'citations':[{'sourceID':d['sources'][0]['id'],'coverage':'metadata'}],'review':{'status':'needsReview'},'details':{'future':{'region':['test']}}}]}
    assert 'false' in sql(import_sql(d))
    assert 'true' in sql(import_sql(d))
    changed=copy.deepcopy(d);changed['senses'][0]['gloss']='changed';sql(import_sql(changed),False)
    assert sql("select count(*) from lexicon_admin.metadata_assertions a join lexicon_admin.records r on (r.dataset_version,r.id)=(a.dataset_version,a.target_id) where a.term_id='register:slang' and a.details @> '{\"future\":{\"region\":[\"test\"]}}';")=='1'
    assert int(sql("select count(*) from lexicon_admin.records where search_vector @@ plainto_tsquery('simple','write');"))>0
    for role in ['anon','authenticated','service_role']:
        sql(f"set role {role}; select * from lexicon_admin.datasets;",False)
        sql(f"set role {role}; "+import_sql(d),False)
    assert sql("select count(*) from pg_class c join pg_namespace n on n.oid=c.relnamespace where n.nspname='lexicon_admin' and c.relkind='r' and c.relrowsecurity;")=='5'
    for field,value in [('targetID','missing'),('targetKind','root'),('termID','missing:term')]:
        bad=copy.deepcopy(d);bad['datasetVersion']='bad-'+field;bad['metadata']['assertions'][0][field]=value;sql(import_sql(bad),False)
        assert sql("select count(*) from lexicon_admin.datasets where version='"+bad['datasetVersion']+"';")=='0'
    bad=copy.deepcopy(d);bad['datasetVersion']='bad-frequency';bad['metadata']['assertions'][0]['termID']='frequency:common';sql(import_sql(bad),False)
    bad['datasetVersion']='good-frequency';bad['metadata']['assertions'][0]['details']={'corpusID':'synthetic','count':20,'totalTokens':1000};sql(import_sql(bad))
    bad=copy.deepcopy(d);bad['datasetVersion']='changed-source';bad['sources'][0]['title']='silently changed';sql(import_sql(bad),False)
    print(f'PASS: {checks} PostgreSQL import, metadata, search, rollback and client isolation checks')
finally:
    subprocess.run(['docker','stop',container],capture_output=True)
