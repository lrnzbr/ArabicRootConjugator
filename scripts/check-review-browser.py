"""Drive the real portal in Orca against tools/review/qa_server.py only.
Run the QA server first. No production cookies, accounts or roles are used.
"""
import argparse,json,subprocess,urllib.request
p=argparse.ArgumentParser();p.add_argument('--page',required=True);p.add_argument('--port',type=int,default=8768);a=p.parse_args()
url=f'http://127.0.0.1:{a.port}/portal/'
steps=0

def call(verb,*args,stdin=None):
 global steps
 cmd=['orca',verb,'--page',a.page,*args]
 if verb in ['click','fill']:cmd+=['--expect-url',url]
 cmd+=['--json']
 r=subprocess.run(cmd,input=stdin,text=True,capture_output=True)
 if r.returncode:raise RuntimeError(r.stderr or r.stdout)
 d=json.loads(r.stdout)
 if not d.get('ok'):raise RuntimeError(d)
 steps+=1
 if steps%20==0:print(json.dumps({'browserActionsCompleted':steps}),flush=True)
 return d['result']
def fill(selector,value):return call('fill','--selector',selector,'--value-stdin',stdin=value)
def click(selector):return call('click','--selector',selector)
def wait(text):return call('wait','--text',text)
def read():return json.dumps(call('exec','--command','read'),ensure_ascii=False)
def assert_text(text):assert text in read(),f'Missing UI text: {text}'
def login(email):
 fill('#auth input[name=email]',email);fill('#auth input[name=password]','local-review-only');click('#auth button[value=login]');wait('Signed in')
def logout():click('#logout');wait('Sign in')
def view(name):click('[data-view='+name+']')
def suggest(text,simulate_lost_receipt=False):
 view('submit');wait('Your submissions')
 for name,value in {'root':'درس','lemma':'درس','translation':text,'language':'en','evidence':'Synthetic local browser test only; not a production dictionary claim.'}.items():fill('#content form [name='+name+']',value)
 if simulate_lost_receipt:
  req=urllib.request.Request(f'http://127.0.0.1:{a.port}/qa/fail-next-submission-response',data=b'{}',headers={'Content-Type':'application/json'})
  with urllib.request.urlopen(req) as response:assert json.load(response)['armed']
  click('#content form button');wait('Synthetic response loss after commit')
  call('reload');wait('Signed in');view('submit');wait('A saved suggestion is waiting for confirmation')
  assert_text(text)
 click('#content form button');wait('Sent for expert review.');assert_text(text)
 if simulate_lost_receipt:
  with urllib.request.urlopen(f'http://127.0.0.1:{a.port}/qa/state') as response:state=json.load(response)
  assert [r['count'] for r in state if r['translation']==text]==[1],state

call('snapshot','--interactive')
# Contributor submission and ownership-aware status.
login('learner@review.test');suggest('Local QA study',simulate_lost_receipt=True);assert_text('Awaiting expert review');logout()
# Registration/confirmation/application (fake Auth, real application RPC and RLS).
email='applicant@review.test'
fill('#auth input[name=email]',email);fill('#auth input[name=password]','local-review-only');click('#auth button[value=signup]');wait('Check your email')
r=urllib.request.Request(f'http://127.0.0.1:{a.port}/qa/confirm',data=json.dumps({'email':email}).encode(),headers={'Content-Type':'application/json'})
with urllib.request.urlopen(r) as response:assert json.load(response)['confirmed']
login(email);view('apply');wait('Apply as an Arabic expert');fill('#content form [name=name]','Local QA Arabic reviewer');fill('#content form [name=qualifications]','Synthetic qualifications for isolated browser testing only.')
click('#content form button');wait('Application status: pending');view('expert');assert_text('Trusted expert access required');logout()
# An existing administrator can grant expertise through the real admin RPC.
login('admin@review.test');view('admin');wait('Local QA Arabic reviewer')
fill('#content article:not(:has(pre)) textarea','Verified synthetic local application')
click('#content article:not(:has(pre)) button:nth-of-type(1)');wait('Local QA Arabic reviewer · approved');logout()
# The newly approved expert can approve somebody else's suggestion.
login(email);view('expert');wait('Local QA study');fill('#content article textarea','Checked against synthetic fixture evidence');click('#content article button:nth-of-type(1)');wait('The review queue is empty.')
view('public');wait('Local QA study');logout()
# A rejected suggestion must never appear in the public dictionary.
login('learner@review.test');suggest('Local QA rejected meaning');logout()
login(email);view('expert');wait('Local QA rejected meaning');fill('#content article textarea','Reject synthetic fixture');click('#content article button:nth-of-type(2)');wait('The review queue is empty.')
view('public');wait('Local QA study');assert 'Local QA rejected meaning' not in read();logout()
# Administrator reversal removes a published item; suspension removes expertise.
login('admin@review.test');view('admin');wait('Manage submissions')
fill('#content article:has(pre) textarea','Withdraw synthetic publication')
click('#content article:has(pre) button:nth-of-type(3)');wait('Status: withdrawn')
fill('#content article:not(:has(pre)) textarea','Suspend synthetic reviewer');click('#content article:not(:has(pre)) button:nth-of-type(3)');wait('Local QA Arabic reviewer · suspended')
assert_text('translation.withdrawn');assert_text('expert.suspended');logout()
login(email);view('expert');assert_text('Trusted expert access required');view('public');assert 'Local QA study' not in read()
print(json.dumps({'passed':True,'browserActions':steps,'productionConnected':False,'covered':['contributor submission','lost response and reload retry','registration confirmation UI','expert application','admin onboarding','expert approval','public publication','rejection','admin withdrawal','expert suspension','audit visibility']}))
