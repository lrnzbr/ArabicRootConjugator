import {normalizeRoot,isRootInput,RootSearchIndex} from './root-search.mjs';
import {categories,FeedbackClient,FeedbackOutbox,meaningContext,cellContext,summaryContext} from './feedback.mjs';
const icons = {
 explore:'<circle cx="10" cy="10" r="6"/><path d="m15 15 5 5M10 7v6M7 10h6"/>',
 bookmark:'<path d="M6 3h12v18l-6-4-6 4z"/>',
 book:'<path d="M12 5C8 2 4 3 2 4v15c4-2 7-1 10 1 3-2 6-3 10-1V4c-3-1-7-2-10 1Zm0 0v15"/>',
 arrow:'<path d="M4 12h16m-6-6 6 6-6 6"/>',
 up:'<path d="M7 10v11H3V10zm0 10h11l3-9h-7l1-7c-1-3-3-1-3 1l-5 6"/>',
 down:'<path d="M7 14V3H3v11zm0-10h11l3 9h-7l1 7c-1 3-3 1-3-1l-5-6"/>'
};
const icon = name => `<svg class="icon" viewBox="0 0 24 24" aria-hidden="true">${icons[name] || icons.arrow}</svg>`;
const webLink = value => typeof value === 'string' && /^https?:\/\//.test(value);
const ar = text => `<span lang="ar" dir="rtl">${escape(text)}</span>`;
const escape = text => String(text).replace(/[&<>"']/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const roman = ['I','II','III','IV','V','VI','VII','VIII','IX','X'];
const letters = [...'ءابتثجحخدذرزسشصضطظعغفقكلمنهوي'];
const main = document.querySelector('#main');
const dialog = document.querySelector('#detail');
// Keep a cached pre-feedback HTML shell usable while the module is updated.
const reportDialog = document.querySelector('#report-dialog') ?? Object.assign(document.createElement('dialog'),{id:'report-dialog'});
reportDialog.setAttribute('aria-labelledby','report-title');
if(!reportDialog.isConnected)document.body.append(reportDialog);
if(!document.querySelector('[data-page="reports"]')){
 const button=document.createElement('button');button.dataset.page='reports';button.className='nav-item';button.textContent='⚑ Your reports';document.querySelector('nav').append(button);
}
let feedbackOutbox, feedbackLoadError;
const isPilot = new URLSearchParams(location.search).get('dataset') === 'pilot';
let entries = [], rootIndex, selected = ['ك','ت','ب'], activePage = 'explore', currentRoot = '', vote = 0, scrollTimers = [], toastTimer;
let saved;
try { saved = new Set(JSON.parse(localStorage.getItem('juthoor.saved') || '[]')); } catch { saved = new Set(); }
const spaced = key => [...key].join(' · ');
const find = key => entries.find(e => e.id === key || e.aliases?.includes(key));
function notify(message) {
 const toast = document.querySelector('#toast'); toast.textContent = message; toast.classList.add('visible');
 clearTimeout(toastTimer); toastTimer = setTimeout(() => toast.classList.remove('visible'), 2200);
}
function persist() {
 try { localStorage.setItem('juthoor.saved', JSON.stringify([...saved])); } catch { notify('Storage unavailable. Saved for this visit only.'); }
 document.querySelector('#saved-count').textContent = saved.size;
}
function navigate(page, key='') {
 location.hash = page === 'root' ? `root/${encodeURIComponent(key)}` : page;
 if(location.hash === `#${page}` && activePage === page) renderRoute();
}
function rootChips() {
 return entries.slice(0,3).map(e => `<button class="root-chip" data-select="${e.id}" aria-label="Choose root ${escape(spaced(e.id))}, ${escape(e.forms[0]?.meaning ?? e.meaning)}"><span class="ar" lang="ar" dir="rtl">${escape(spaced(e.id))}</span><span class="en">${escape(e.forms[0]?.meaning ?? e.meaning)}</span></button>`).join('');
}
function garden() {
 return `<aside class="garden" aria-label="A word family illustration">
 <svg class="garden-art" viewBox="0 0 280 285" role="img" aria-label="The root كتب branches into book, writer and library">
 <circle cx="140" cy="148" r="97" fill="none" stroke="#ccd5be" stroke-dasharray="2 6"/>
 <circle cx="140" cy="148" r="67" fill="none" stroke="#d6dec8"/>
 <g fill="none" stroke="#849b72" stroke-width="1.1"><path d="M140 246V148Q140 104 74 84M140 178Q140 125 215 103M140 149V52"/><path d="M140 246q-14 10-29 13m29-13 15 16m-15-16-3 22m3-30q-27-13-37-37m37 22q23-2 43-27"/></g>
 <path d="M140 166Q104 163 101 135q35-1 39 31Z" fill="#9bac83"/><path d="M141 199q35-1 39-32-33 2-39 32Z" fill="#758f66"/>
 <g text-anchor="middle"><rect x="98" y="12" width="84" height="50" rx="25" fill="#f8f7ef" stroke="#cad5be"/><text x="140" y="43" class="garden-word" lang="ar">كِتَاب</text><text x="140" y="77" class="garden-label">BOOK</text>
 <rect x="5" y="80" width="89" height="50" rx="25" fill="#f8f7ef" stroke="#cad5be"/><text x="49" y="112" class="garden-word" lang="ar">كَاتِب</text><text x="49" y="145" class="garden-label">WRITER</text>
 <rect x="186" y="103" width="90" height="50" rx="25" fill="#f8f7ef" stroke="#cad5be"/><text x="231" y="135" class="garden-word" lang="ar">مَكْتَبَة</text><text x="231" y="168" class="garden-label">LIBRARY</text>
 <text x="140" y="282" font-family="var(--arabic)" font-size="22" fill="#496440">ك · ت · ب</text></g>
 </svg><div class="garden-divider"></div><p class="eyebrow">CONNECTED BY A ROOT</p><h2>A world inside<br>a word.</h2><p>Different words. Shared beginnings.<br>Discover the threads that tie Arabic together.</p><a href="#guide">How roots work ↗</a></aside>`;
}
function home() {
 main.innerHTML = `<div class="home-grid"><section><p class="eyebrow">THE BEAUTY IS IN THE BEGINNINGS</p>
 <h1 class="hero-heading">Big meanings.<br><em>Small beginnings.</em></h1>
 <p class="intro">Three letters. A whole family of words.<br>Choose a root and see what grows.</p>
 <form id="root-search" class="root-search"><label for="root-query">ALREADY KNOW THE ROOT?</label><div><input id="root-query" aria-label="Type an Arabic root" placeholder="e.g. ك ت ب" autocomplete="off" spellcheck="false" dir="auto"><button type="submit">Look up ↗</button></div><p id="root-search-message" role="status"></p><div id="root-suggestions"></div></form>
 <div class="picker-panel"><div class="section-line"><p class="eyebrow">BUILD YOUR ROOT</p><span class="hint">← read from right to left</span></div>
 <div class="wheels">${[2,1,0].map(i=>`<div class="wheel-card"><span class="ordinal">0${i+1}</span><button class="wheel-button" data-step="-1" data-column="${i}" aria-label="Previous letter for root position ${i+1}">⌃</button><div class="selection-band"></div><div class="wheel-window" role="listbox" tabindex="0" aria-label="Root letter ${i+1}" data-column="${i}">${letters.map(l=>`<div class="wheel-letter${l===selected[i]?' selected':''}" role="option" aria-selected="${l===selected[i]}" id="letter-${i}-${letters.indexOf(l)}" data-letter="${l}" lang="ar">${l}</div>`).join('')}</div><button class="wheel-button down" data-step="1" data-column="${i}" aria-label="Next letter for root position ${i+1}">⌄</button></div>`).join('')}</div>
 <div id="root-reading" class="root-reading" aria-live="polite"></div>
 <button class="primary" id="conjugate"><span class="button-spacer"></span>Conjugate ${icon('arrow')}</button></div>
 <p class="eyebrow try-label">A FEW ROOTS TO GET YOU STARTED</p><div class="suggestions">${rootChips()}</div></section>${garden()}</div>
 ${entries.length>3?`<section class="pilot-section"><div class="section-line"><h2 class="section-title">Browse all roots</h2>${isPilot?'<a href="../data/pilot/credits.html" class="subtle">Credits &amp; license ↗</a>':''}</div><p class="subtle">Dictionary drafts · Arabic editorial review pending</p><div class="pilot-index">${entries.map(e=>`<button class="root-chip" data-browse="${escape(e.id)}"><span class="ar" lang="ar" dir="rtl">${escape(spaced(e.id))}</span><span class="en">${e.forms.length} ${e.forms.length===1?'sense':'senses'}</span></button>`).join('')}</div></section>`:''}
 <button class="spotlight" id="spotlight"><div><p class="eyebrow">THE ROOT SPOTLIGHT · ع ل م</p><h3>${isPilot?'Dictionary drafts, ready to explore.':'A little knowledge. A lot of possibility.'}</h3><p>${isPilot?'Start with knowing. Compare the senses and follow their sources.':'From knowing, to teaching, to learning. Follow the connection.'}</p></div><div class="spotlight-root" lang="ar" dir="rtl">ع · ل · م</div><span class="round-arrow">↗</span></button>`;
 document.querySelectorAll('.wheel-window').forEach(wheel => {
   const i=Number(wheel.dataset.column);
   wheel.scrollTop = letters.indexOf(selected[i]) * wheel.querySelector('.wheel-letter').offsetHeight;
   wheel.addEventListener('scroll', () => {
     clearTimeout(scrollTimers[i]);
     scrollTimers[i]=setTimeout(()=>{
       const idx=Math.max(0,Math.min(letters.length-1,Math.round(wheel.scrollTop/wheel.querySelector('.wheel-letter').offsetHeight)));
       selected[i]=letters[idx]; updateWheel(wheel); updateReading();
     },65);
   });
   wheel.addEventListener('keydown', event => {
     if(!['ArrowUp','ArrowDown','Home','End'].includes(event.key))return;
     event.preventDefault();
     const idx = event.key==='Home'?0:event.key==='End'?letters.length-1:letters.indexOf(selected[i])+(event.key==='ArrowDown'?1:-1);
     chooseLetter(i, letters[Math.max(0,Math.min(letters.length-1,idx))]);
   });
   wheel.querySelectorAll('[data-letter]').forEach(option=>option.onclick=()=>chooseLetter(i,option.dataset.letter));
 });
 document.querySelectorAll('[data-step]').forEach(button=>button.onclick=()=>{
   const i=Number(button.dataset.column), idx=letters.indexOf(selected[i])+Number(button.dataset.step);
   chooseLetter(i,letters[Math.max(0,Math.min(letters.length-1,idx))]);
 });
 document.querySelectorAll('[data-select]').forEach(button=>button.onclick=()=>{
   [...button.dataset.select].forEach((l,i)=>chooseLetter(i,l));
 });
 document.querySelector('#conjugate').onclick=()=>navigate('root',selected.join(''));
 document.querySelectorAll('[data-browse]').forEach(button=>button.onclick=()=>navigate('root',button.dataset.browse));
 const query=document.querySelector('#root-query'),message=document.querySelector('#root-search-message');
 query.oninput=()=>{
  message.textContent='';
  document.querySelector('#root-suggestions').innerHTML=rootIndex.suggestions(query.value).map(e=>`<button type="button" data-search-root="${escape(e.id)}"><span lang="ar" dir="rtl">${escape(spaced(e.id))}</span> ${escape(e.meaning)}</button>`).join('');
  document.querySelectorAll('[data-search-root]').forEach(b=>b.onclick=()=>navigate('root',b.dataset.searchRoot));
 };
 document.querySelector('#root-search').onsubmit=event=>{
  event.preventDefault();const key=normalizeRoot(query.value);
  if(!isRootInput(key)){message.textContent='Enter three Arabic root letters. Spaces and vowel marks are welcome.';return;}
  navigate('root',rootIndex.lookup(key)?.id??key);
 };
 document.querySelector('#spotlight').onclick=()=>navigate('root','علم');
 document.querySelectorAll('.wheel-window').forEach(updateWheel);
 updateReading();
}
function updateWheel(wheel){
 wheel.querySelectorAll('.wheel-letter').forEach(option=>{
   const chosen=option.dataset.letter===selected[Number(wheel.dataset.column)];
   option.classList.toggle('selected',chosen);option.setAttribute('aria-selected',chosen);
 });
 wheel.setAttribute('aria-activedescendant',`letter-${wheel.dataset.column}-${letters.indexOf(selected[Number(wheel.dataset.column)])}`);
 wheel.setAttribute('aria-label',`Root letter ${Number(wheel.dataset.column)+1}: ${selected[Number(wheel.dataset.column)]}`);
}
function chooseLetter(i,letter){
 selected[i]=letter;
 const wheel=document.querySelector(`.wheel-window[data-column="${i}"]`);
 wheel.scrollTop=letters.indexOf(letter)*wheel.querySelector('.wheel-letter').offsetHeight;
 updateWheel(wheel);updateReading();
}
function updateReading(){
 const key=selected.join(''),entry=find(key);
 document.querySelector('#root-reading').innerHTML=`${ar(spaced(key))}<span>·</span><span>${entry?entry.transliteration:'Your next discovery'}</span>`;
}
function formCards(entry){
 return entry.forms.map(f=>`<button class="form-card" data-form="${escape(f.id)}"><span class="form-number">${roman[f.number-1]}</span><span><span class="meaning">${escape(f.meaning)}</span><span class="latin">${escape(f.transliteration)}</span></span><span class="form-arabic" lang="ar" dir="rtl">${escape(f.arabic)}</span><span class="arrow">↗</span></button>`).join('');
}
function rootPage(key){
 currentRoot=key;const entry=find(key);
 if(!entry){
  main.innerHTML=`<button class="back-link" id="back">← Back to the explorer</button><section class="empty-state"><p class="eyebrow">THE DICTIONARY IS STILL GROWING</p><div class="root-title" lang="ar" dir="rtl" style="text-align:left">${escape(spaced(key))}</div><h1 class="page-title">A root to explore later.</h1><p>This combination isn’t in our small sample dictionary. That doesn’t tell us whether it is a real root. We’ll only show meanings when there is an entry to support them.</p><p>In the meantime, try one of these:</p><div class="suggestions">${rootChips()}</div></section>`;
  document.querySelector('#back').onclick=()=>navigate('explore');
  document.querySelectorAll('[data-select]').forEach(b=>b.onclick=()=>navigate('root',b.dataset.select));return;
 }
 main.innerHTML=`<button class="back-link" id="back">← Back to the explorer</button><div class="results-top"><div><p class="eyebrow">THE ROOT FAMILY</p><h1 class="root-title" lang="ar" dir="rtl">${escape(spaced(key))}</h1><div class="transliteration">${escape(entry.transliteration)}</div></div><button class="save-button ${saved.has(key)?'saved':''}" aria-label="${saved.has(key)?'Unsave':'Save'} root" aria-pressed="${saved.has(key)}">${icon('bookmark')}</button></div>
 <h2 class="page-title">${escape(entry.meaning)}</h2><p class="root-summary">${escape(entry.note)}</p><span class="tag ${entry.kind==='Hollow root'?'irregular':''}">${escape(entry.kind)}</span><span class="tag">${isPilot?'Arabic variety unreviewed':'MSA · sample entry'}</span>
 <div class="results-grid"><section><div class="section-line"><h2 class="section-title">Follow the forms</h2><span class="subtle">${entry.forms.length} ${entry.forms.length===1?'entry':'entries'}</span></div><div class="form-list">${formCards(entry)}</div>
 <details class="other-forms"><summary>What about the other forms I–X?</summary><p>These forms have not been reviewed for this sample. Missing content does not mean a form is impossible or unattested.</p>${roman.map((r,i)=>entry.forms.some(f=>f.number===i+1)?'':`<div class="unreviewed"><span>Form ${r}</span><span>${escape(entry.availability.find(a=>a.formNumber===i+1)?.status==='notAttestedInSource'?'Not found in cited source':entry.availability.find(a=>a.formNumber===i+1)?.status==='attested'?'Attested in source':'Not yet reviewed')}</span></div>`).join('')}</details></section>
 <aside class="note-card"><span class="big-symbol">✳</span><p class="eyebrow">A NOTE FOR THE CURIOUS</p><h3>${entry.kind==='Hollow root'?'Some roots take their own path.':'The pattern is a clue.'}</h3><p>${entry.kind==='Hollow root'?'In قول, the و is part of the root, even when it changes shape in a word. قَالَ, يَقُولُ and قُلْ need explicit forms.':'Patterns help you notice connections. They don’t guarantee a meaning, or even that a word exists. Each form needs its own dictionary entry.'}</p><a href="#guide" class="subtle">More in the field notes ↗</a></aside></div>
 <p class="source-note">${isPilot?'Imported pilot · adapted from Wiktionary contributors · Arabic editorial review pending. <a href="../data/pilot/credits.html">CC BY-SA 4.0 · credits and changes</a>':'Dictionary drafts · awaiting Arabic editorial review. PDF-derived meanings identify their source and page.'}<br>${webLink(entry.source)?`<a href="${escape(entry.source)}" target="_blank" rel="noopener">Root reference ↗</a>`:'Root reference not yet recorded'} · ${isPilot?'Open each meaning for its specific entry reference.':'The reference establishes root usage; modern senses and original examples need separate review.'}</p>`;
 document.querySelector('#back').onclick=()=>navigate('explore');
 document.querySelector('.save-button').onclick=()=>{
   if(saved.has(key)){saved.delete(key);notify('Root removed from your collection');}else{saved.add(key);notify('A new root in your collection');}
   persist();rootPage(key);
 };
 document.querySelectorAll('[data-form]').forEach(b=>b.onclick=()=>showForm(entry,b.dataset.form));
}
function conjugationRows(section){
 return section.rows.map(row=>`<div class="conjugation-row"><div><span class="pronoun" lang="ar" dir="rtl">${escape(row.pronoun)}</span><span class="pronoun-label">${escape(row.label)}</span></div><div class="conjugation-surface">${row.variants.length?row.variants.map(v=>`<span lang="ar" dir="rtl">${escape(v.text)}</span>`).join(' / '):`<span class="missing-form">${row.status==='notApplicable'?'Not applicable':'Not yet recorded'}</span>`}<span class="cell-origin">${escape(row.status==='available'?({generated:'Generated · unreviewed',imported:'Imported form',lexicalOverride:'Stored form'}[row.origin]??'Not yet supported'):(row.reason??'No form recorded.'))}</span></div><button class="report-flag" data-report-row="${escape(row.id)}" aria-label="Report ${escape(section.title)}, ${escape(row.label)}">⚑</button></div>`).join('');
}
function conjugationPanel(form){
 const sections=form.conjugation??[];
 if(!sections.length)return `<p class="source-note">${escape(form.conjugationNote??'Full conjugation is not yet supported for this entry.')}</p>`;
 return `<details class="conjugation"><summary>Explore conjugation</summary><p class="conjugation-note">${escape(form.conjugationNote)}</p><label for="conjugation-section">Choose tense or mood</label><select id="conjugation-section">${sections.map(s=>`<option value="${escape(s.id)}">${escape(s.title)}</option>`).join('')}</select><div id="conjugation-rows" aria-live="polite">${conjugationRows(sections[0])}</div><p class="source-note">Active voice · two-person dual forms are shared by both genders. Generated patterns show grammar, not a new dictionary meaning.</p></details>`;
}
function showForm(entry,id){
 const form=entry.forms.find(f=>f.id===id);const number=form.number;vote=0;
 dialog.innerHTML=`<div class="detail-inner"><div class="detail-header"><p class="eyebrow">${escape(spaced(entry.id))} &nbsp; / &nbsp; FORM ${roman[number-1]}</p><button class="close-button" aria-label="Close verb detail">×</button></div><div class="word-hero"><h2 class="detail-word" id="detail-title" lang="ar" dir="rtl">${escape(form.arabic)}</h2><div class="latin">${escape(form.transliteration || "Transliteration not recorded")}</div></div><h3 class="detail-meaning">${escape(form.meaning)}</h3><button class="report-link" id="report-meaning">⚑ Report this meaning</button><p class="detail-explanation">${escape(form.note)}</p>${(form.metadata??[]).map(b=>`<p class="subtle">${escape(b.label)}${b.reviewStatus==='needsReview'?' · draft':''}</p>`).join('')}
 <p class="eyebrow" style="margin-top:26px">THREE WAYS TO USE IT</p><div class="tense-table">${[['Past · he',form.arabic],['Present · he',form.present],['Imperative · you (m. sg.)',form.imperative]].map(([label,word],i)=>`<div class="tense-row"><span>${label}</span>${word?`<span class="ar" lang="ar" dir="rtl">${escape(word)}</span>`:'<span class="subtle">Not yet recorded</span>'}<button class="report-flag" data-summary-cell="${i}" aria-label="Report ${escape(label)}">⚑</button></div>`).join('')}</div>
 ${conjugationPanel(form)}
 <div class="example-box"><p class="eyebrow">IN A SENTENCE</p>${form.example&&form.translation?`<p class="ar" lang="ar" dir="rtl">${escape(form.example)}</p><p class="translation">${escape(form.translation)}</p>`:'<p class="translation">An example has not been recorded yet.</p>'}<p class="original">${isPilot?'No example imported · editorial review pending':'Original learning example · editorial review pending'}</p></div>
 ${webLink(form.source)?`<p class="source-note"><a href="${escape(form.source)}" target="_blank" rel="noopener">Entry reference ↗</a></p>`:''}
 ${isPilot?'<p class="source-note">Adapted from Wiktionary contributors. <a href="../data/pilot/credits.html">CC BY-SA 4.0 · credits and changes</a>. Arabic variety and sense review pending.</p>':''}
 <div class="voting"><h3>Does this translation help?</h3><button class="vote-button" data-vote="1" aria-pressed="false">${icon('up')}Helpful</button><button class="vote-button" data-vote="-1" aria-pressed="false">${icon('down')}Needs work</button><p class="vote-note">Voting preview · this view only. Community voting comes later.</p></div></div>`;
 dialog.querySelector('.close-button').onclick=()=>dialog.close();
 dialog.querySelector('#report-meaning').onclick=()=>showReport(meaningContext(entry,form));
 dialog.querySelectorAll('[data-summary-cell]').forEach(b=>b.onclick=()=>showReport(summaryContext(entry,form,Number(b.dataset.summaryCell))));
 const bindReportRows=section=>dialog.querySelectorAll('[data-report-row]').forEach(b=>b.onclick=()=>{
  const row=section.rows.find(r=>r.id===b.dataset.reportRow);if(row)showReport(cellContext(entry,form,section,row));
 });
 if(form.conjugation?.length)bindReportRows(form.conjugation[0]);
 const sectionPicker=dialog.querySelector('#conjugation-section');
 if(sectionPicker)sectionPicker.onchange=()=>{
   const section=form.conjugation.find(s=>s.id===sectionPicker.value);
   if(section){dialog.querySelector('#conjugation-rows').innerHTML=conjugationRows(section);bindReportRows(section);}
 };
 dialog.querySelectorAll('[data-vote]').forEach(b=>b.onclick=()=>{
   vote=vote===Number(b.dataset.vote)?0:Number(b.dataset.vote);
   dialog.querySelectorAll('[data-vote]').forEach(button=>{const active=Number(button.dataset.vote)===vote;button.classList.toggle('selected',active);button.setAttribute('aria-pressed',active);});
   dialog.querySelector('.vote-note').textContent=vote?'Feedback selected for this preview. Nothing submitted online.':'Voting preview · this view only. Community voting comes later.';
 });
 dialog.scrollTop=0;dialog.showModal();
}
function showReport(context){
 reportDialog.innerHTML=`<div class="detail-inner"><div class="detail-header"><p class="eyebrow">HELP THE DICTIONARY GROW</p><button class="close-button" aria-label="Close issue report">×</button></div><h2 id="report-title" class="report-title">Report an inconsistency</h2><div class="report-context"><span lang="ar" dir="rtl">${escape(spaced(context.root))}</span><p class="${context.target==='inflection'&&context.displayedText?'report-arabic':''}">${escape(context.displayedText||'An unrecorded form')}</p>${context.cellLabel?`<p class="source-note">${escape(context.cellLabel)}</p>`:''}</div><form id="issue-form"><label for="issue-category">What needs work?</label><select id="issue-category">${Object.entries(categories).map(([id,title])=>`<option value="${id}" ${id===(context.target==='inflection'?(context.displayedText?'arabicForm':'missingData'):'meaning')?'selected':''}>${title}</option>`).join('')}</select><label for="issue-comment">What did you notice?</label><textarea id="issue-comment" rows="4" maxlength="2000" required></textarea><label for="issue-suggestion">Suggested correction (optional)</label><textarea id="issue-suggestion" rows="2" maxlength="500" dir="auto"></textarea><p class="source-note">No account form needed. Reports include the exact entry and stay saved if sending fails. Suggestions are reviewed before dictionary entries change.</p><p id="issue-status" role="status"></p><button type="submit" class="primary">Send report ↗</button></form></div>`;
 reportDialog.querySelector('.close-button').onclick=()=>reportDialog.close();
 reportDialog.querySelector('#issue-form').onsubmit=async event=>{
  event.preventDefault();const status=reportDialog.querySelector('#issue-status'),button=reportDialog.querySelector('button[type=submit]');
  try{
   if(!feedbackOutbox)throw new Error(feedbackLoadError??'This device couldn’t save the report. Please keep your note and try again.');
   const id=feedbackOutbox.add(context,reportDialog.querySelector('#issue-category').value,reportDialog.querySelector('#issue-comment').value,reportDialog.querySelector('#issue-suggestion').value);
   button.disabled=true;button.textContent='Sending…';await feedbackOutbox.flush();
   const report=feedbackOutbox.reports.find(r=>r.id===id);
   status.textContent=report.delivery==='submitted'?'Sent for review. Thank you.':report.lastError??'Saved on this device. Waiting to send.';
   button.type='button';button.disabled=false;button.textContent='Done';button.onclick=()=>reportDialog.close();
  }catch(error){status.textContent=error.message??'Couldn’t save this report. Please retry.';button.disabled=false;button.textContent='Send report ↗';}
 };
 reportDialog.showModal();
}
function reportsPage(){
 const reports=feedbackOutbox?.reports??[];
 main.innerHTML=`<p class="eyebrow">YOUR CONTRIBUTIONS</p><h1 class="page-title">Help words find their meaning.</h1><p class="intro">Flag a meaning or a verb form when something looks wrong.<br>Suggestions are reviewed before entries change.</p>${feedbackLoadError?`<p>${escape(feedbackLoadError)}</p>`:''}${reports.length?reports.slice().reverse().map(r=>`<article class="report-card"><p class="eyebrow">${escape(categories[r.category])} · ${r.delivery==='submitted'?'SENT FOR REVIEW':r.delivery==='draft'?'KEPT ON THIS DEVICE':'WAITING TO SEND'}</p><h2 lang="ar" dir="rtl">${escape(spaced(r.context.root))}</h2><p>${escape(r.context.displayedText||'An unrecorded form')}</p>${r.context.cellLabel?`<p class="source-note">${escape(r.context.cellLabel)}</p>`:''}<p>${escape(r.comment)}</p>${r.suggestedText?`<p>Suggested: ${escape(r.suggestedText)}</p>`:''}${r.lastError?`<p class="source-note">${escape(r.lastError)}</p>`:''}${r.delivery==='queued'?`<button class="report-link" data-hold-report="${escape(r.id)}">Keep on this device</button>`:r.delivery==='draft'?`<button class="report-link" data-resume-report="${escape(r.id)}">Send this report</button>`:''}</article>`).join(''):'<p class="source-note">No reports yet. Look for the flag beside a meaning or conjugation form.</p>'}${reports.some(r=>r.delivery==='queued')?'<button class="primary" id="retry-reports">Retry queued reports ↗</button>':''}`;
 document.querySelectorAll('[data-hold-report]').forEach(b=>b.onclick=()=>{try{feedbackOutbox.hold(b.dataset.holdReport);reportsPage();}catch{notify('Couldn’t update the saved report.');}});
 document.querySelectorAll('[data-resume-report]').forEach(b=>b.onclick=async()=>{try{feedbackOutbox.resume(b.dataset.resumeReport);await feedbackOutbox.flush();reportsPage();}catch{notify('Report remains saved on this device.');}});
 const retry=document.querySelector('#retry-reports');if(retry)retry.onclick=async()=>{retry.disabled=true;retry.textContent='Sending…';try{await feedbackOutbox.flush();}catch{notify('Reports remain saved on this device.');}reportsPage();};
}
function savedPage(){
 const collection=entries.filter(e=>saved.has(e.id));
 main.innerHTML=`<p class="eyebrow">YOUR COLLECTION</p><h1 class="page-title" style="font-size:48px">Words to return to.</h1><p class="intro">A growing collection of your own discoveries.</p>${collection.length?`<div class="collection">${collection.map(e=>`<button class="form-card" data-root="${e.id}"><span><span class="meaning">${escape(e.meaning)}</span><span class="latin">${e.forms.length} ${e.forms.length===1?'entry':'entries'}</span></span><span class="form-arabic" lang="ar" dir="rtl">${escape(spaced(e.id))}</span></button>`).join('')}</div>`:'<div class="empty-state"><span style="font-size:38px">✳</span><h2 class="section-title">Every collection starts with one root.</h2><p>Open a root and tap the bookmark. Your saved roots will be waiting here, on this browser.</p><button class="primary" id="start-exploring" style="max-width:270px;margin-top:24px">Find your first root ↗</button></div>'}`;
 document.querySelectorAll('[data-root]').forEach(b=>b.onclick=()=>navigate('root',b.dataset.root));
 document.querySelector('#start-exploring')?.addEventListener('click',()=>navigate('explore'));
}
function guidePage(){
 main.innerHTML=`<p class="eyebrow">FIELD NOTES · 001</p><h1 class="hero-heading">A world inside<br><em>a word.</em></h1><p class="intro" style="max-width:530px">Many Arabic words share a family of three root consonants.<br>Learning to spot them opens up a different way to see the language.</p><div class="guide-grid">${[['01','Find the letters.','Select the first root consonant on the right. Scroll each wheel, or use the arrow buttons. The three letters identify the family.'],['02','Follow the family.','Explore the verb forms with entries. A change in pattern can change a meaning, but each meaning needs dictionary evidence.'],['03','Make it yours.','Read a sentence. Notice the vowels. Save a root to come back to. A little curiosity adds up.']].map(([n,h,p])=>`<section class="guide-card"><p class="eyebrow">${n}</p><h3>${h}</h3><p>${p}</p></section>`).join('')}</div><div class="guide-example"><p class="eyebrow">ONE ROOT, DIFFERENT PERSPECTIVES</p><span class="ar" lang="ar" dir="rtl">عَلِمَ ← عَلَّمَ ← تَعَلَّمَ</span>Know. Teach. Learn. The root ع ل م connects them.<p class="subtle">Weak, hollow, doubled and hamzated roots require explicit forms and exceptions. Not all three-letter combinations have a dictionary entry.</p><button class="back-link" style="margin:16px 0 0" id="guide-try">Explore this root ↗</button></div><p class="source-note">${isPilot?`This pilot includes ${entries.length} roots and ${entries.reduce((n,e)=>n+e.forms.length,0)} imported senses. Definitions are adapted from Wiktionary contributors under CC BY-SA 4.0. Arabic variety and editorial review are pending. <a href="../data/pilot/credits.html">Credits and license</a>.`:'This growing edition includes dictionary drafts and original learning examples awaiting Arabic editorial review.'}<br>Source-derived meanings retain their provenance. Missing forms and examples remain unrecorded.</p>`;
 document.querySelector('#guide-try').onclick=()=>navigate('root','علم');
}
function renderRoute(){
 scrollTimers.forEach(clearTimeout);scrollTimers=[];
 if(dialog.open)dialog.close();
 if(reportDialog.open)reportDialog.close();
 const [page,encoded]=(location.hash.slice(1)||'explore').split('/');
 activePage=['saved','guide','root','reports'].includes(page)?page:'explore';
 document.querySelectorAll('[data-page]').forEach(b=>{const active=b.dataset.page===(activePage==='root'?'explore':activePage);b.classList.toggle('active',active);if(active)b.setAttribute('aria-current','page');else b.removeAttribute('aria-current');});
 document.querySelector('#breadcrumb').textContent={explore:'THE EXPLORER',saved:'SAVED ROOTS',guide:'FIELD NOTES',reports:'YOUR REPORTS',root:'THE EXPLORER / ROOT FAMILY'}[activePage];
 if(activePage==='root'){let key='';try{key=decodeURIComponent(encoded||'');}catch{}rootPage(key);}
 else if(activePage==='saved')savedPage();else if(activePage==='guide')guidePage();else if(activePage==='reports')reportsPage();else home();
 window.scrollTo(0,0);
 main.focus({preventScroll:true});
}
window.addEventListener('resize',()=>{
 if(activePage==='explore')document.querySelectorAll('.wheel-window').forEach(wheel=>{
  wheel.scrollTop=letters.indexOf(selected[Number(wheel.dataset.column)])*wheel.querySelector('.wheel-letter').offsetHeight;
 });
});
document.querySelectorAll('[data-icon]').forEach(e=>e.innerHTML=icon(e.dataset.icon));
document.querySelectorAll('[data-page]').forEach(b=>b.onclick=()=>navigate(b.dataset.page));
dialog.addEventListener('click',event=>{if(event.target===dialog){const r=dialog.getBoundingClientRect();if(event.clientX<r.left)dialog.close();}});
try{
 document.querySelector('#dataset').value=isPilot?'pilot':'seed';
 document.querySelector('.edition').textContent=isPilot?'THE DICTIONARY PILOT · 001':'THE GROWING DICTIONARY · 001';
 document.querySelector('#dataset').onchange=event=>{const url=new URL(location.href);if(event.target.value==='pilot')url.searchParams.set('dataset','pilot');else url.searchParams.delete('dataset');location.href=url.href;};
 document.querySelector('#preview-badge').textContent=isPilot?'UNREVIEWED':'UI PREVIEW';
 const response=await fetch(isPilot?'../data/pilot/preview-data.json':'./preview-data.json');
 if(!response.ok)throw new Error('Dictionary file unavailable');
 entries=await response.json();rootIndex=new RootSearchIndex(entries);
 try{const configResponse=await fetch('../config/feedback-config.json');if(!configResponse.ok)throw new Error('Review configuration is unavailable.');const config=await configResponse.json();feedbackOutbox=new FeedbackOutbox(localStorage,new FeedbackClient({config,storage:localStorage}));}
 catch{feedbackLoadError='Earlier reports or device storage couldn’t be loaded. Existing reports have been kept.';}
 document.querySelector('.footer span:last-child').textContent=isPilot?`${entries.length} pilot roots · review pending`:`${entries.length} roots · review pending`;persist();renderRoute();window.addEventListener('hashchange',renderRoute);
}catch(error){main.innerHTML='<div class="load-error"><h1>The seed dictionary could not load.</h1><p>Run the preview server from the repository root: <code>python3 -m http.server 8766</code>, then open <code>http://localhost:8766/prototype/</code>.</p></div>';console.error(error);}
