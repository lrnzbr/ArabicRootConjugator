#!/usr/bin/env python3
"""Awzaan's local, checkpointed PDF-to-lexicon content worker (stdlib + macOS PDFKit)."""
from __future__ import annotations

import argparse
import base64
import contextlib
import copy
import datetime as dt
import fcntl
import hashlib
import json
import math
import os
from pathlib import Path
import re
import shutil
import sqlite3
import subprocess
import sys
import tempfile
import unicodedata

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[1]
VERSION = "pdf-verbs-2"
PROMPT_REVISION = VERSION + ":" + hashlib.sha256((HERE/"extract-prompt.txt").read_bytes() + (HERE/"extraction.schema.json").read_bytes()).hexdigest()[:16]
RADICALS = set("\u0621\u0628\u062a\u062b\u062c\u062d\u062e\u062f\u0630\u0631\u0632\u0633\u0634\u0635\u0636\u0637\u0638\u0639\u063a\u0641\u0642\u0643\u0644\u0645\u0646\u0647\u0648\u064a")
PENDING = {"status": "needsReview"}
COLLECTIONS = ("sources", "roots", "formAvailability", "lexemes", "senses", "inflectedForms", "examples", "proposals")


class AgentError(Exception):
    pass


def packed(value):
    return json.dumps(value, ensure_ascii=False, sort_keys=True, separators=(",", ":"))


def digest(value):
    return hashlib.sha256(value if isinstance(value, bytes) else value.encode()).hexdigest()


def file_digest(path):
    h = hashlib.sha256()
    with Path(path).open("rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def now():
    return dt.datetime.now(dt.timezone.utc).isoformat()


def normalized(value):
    return " ".join(unicodedata.normalize("NFKC", value).split())


def atomic_bytes(path, value):
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, temporary = tempfile.mkstemp(dir=path.parent, prefix="." + path.name)
    try:
        with os.fdopen(fd, "wb") as f:
            f.write(value)
            f.flush()
            os.fsync(f.fileno())
        os.replace(temporary, path)
    finally:
        if os.path.exists(temporary): os.unlink(temporary)


def atomic_json(path, value):
    atomic_bytes(path, (json.dumps(value,ensure_ascii=False,indent=2,sort_keys=True)+"\n").encode())


def checked(command, **kwargs):
    result = subprocess.run([str(x) for x in command], capture_output=True, text=True, **kwargs)
    if result.returncode:
        raise AgentError(f"Command failed ({result.returncode}): {command[0]}\n{result.stderr[-3000:]}")
    return result.stdout


def compile_tool(state, name, sources):
    folder = state / "bin"
    folder.mkdir(parents=True, exist_ok=True)
    target, fingerprint = folder / name, folder / (name + ".sha256")
    signature = digest(b"".join(Path(p).read_bytes() for p in sources))
    if not target.exists() or not fingerprint.exists() or fingerprint.read_text() != signature:
        temporary = folder / (name + ".new")
        checked(["swiftc", "-module-cache-path", folder / "modules", *sources, "-o", temporary], timeout=180)
        temporary.replace(target)
        fingerprint.write_text(signature)
    return target


def pdf_tool(state):
    return compile_tool(state, "pdf-extract", [HERE / "pdf_extract.swift"])


def lexicon_tool(state):
    return compile_tool(state, "lexicon-tool", [REPO / p for p in (
        "ArabicRootTranslator/Model.swift", "ArabicRootTranslator/SoundFormIMorphology.swift",
        "ArabicRootTranslator/RootSearch.swift", "scripts/lexicon-tool.swift")])


class Store:
    def __init__(self, state):
        self.state = Path(state).resolve()
        self.state.mkdir(parents=True, exist_ok=True, mode=0o700)
        self.db = sqlite3.connect(self.state / "content.sqlite3", timeout=30)
        self.db.row_factory = sqlite3.Row
        self.db.execute("pragma foreign_keys=on")
        self.db.execute("pragma journal_mode=WAL")
        self.db.executescript("""
        create table if not exists sources(
            id text primary key, sha256 text not null unique, path text not null,
            title text not null, rights text not null, page_count integer not null, registered_at text not null);
        create table if not exists pages(
            source_id text not null references sources(id), page integer not null,
            label text not null, text text not null, sha256 text not null,
            primary key(source_id,page));
        create virtual table if not exists page_search using fts5(source_id UNINDEXED,page UNINDEXED,text);
        create table if not exists jobs(
            id text primary key, source_id text not null, page integer not null,
            prompt_version text not null, status text not null check(status in ('queued','running','completed','failed')),
            attempts integer not null default 0, started_at text, finished_at text, error text,
            rejections text, result_sha256 text, unique(source_id,page,prompt_version),
            foreign key(source_id,page) references pages(source_id,page));
        create table if not exists candidates(
            id text primary key, job_id text not null references jobs(id), source_id text not null references sources(id),
            page integer not null, root text not null, lemma text not null, form integer not null,
            payload text not null, search_text text not null,
            decision text not null default 'pending' check(decision in ('pending','accepted','rejected')),
            reviewer text, reviewed_at text, review_note text);
        create table if not exists candidate_relations(
            candidate_id text primary key references candidates(id),
            related_candidate_id text not null references candidates(id), reason text not null);
        create table if not exists candidate_warnings(
            candidate_id text not null references candidates(id), field text not null,
            proposal text not null, reason text not null, primary key(candidate_id,field,proposal));
        create table if not exists metadata_packages(
            id text primary key, payload text not null, created_at text not null);
        create table if not exists audit(
            id integer primary key, at text not null, event text not null, detail text not null);
        """)

    def audit(self, event, detail):
        self.db.execute("insert into audit(at,event,detail) values(?,?,?)", (now(), event, packed(detail)))

    def register(self, path, title, rights="unresolved"):
        path = Path(path).expanduser().resolve()
        if path.suffix.lower() != ".pdf" or not path.is_file():
            raise AgentError("A readable local PDF is required")
        sha = file_digest(path)
        source_id = "source:pdf:" + sha
        existing = self.db.execute("select * from sources where id=?", (source_id,)).fetchone()
        if existing:
            if (existing["title"], existing["rights"]) != (title, rights):
                raise AgentError("Source already registered with different title/rights; do not silently rewrite provenance")
            with self.db:
                self.db.execute("update sources set path=? where id=?", (str(path), source_id))
            return dict(existing) | {"path": str(path), "alreadyRegistered": True}
        folder = self.state / "pages" / sha
        env = dict(os.environ, AWZAAN_PDF_RENDER="0")
        checked([pdf_tool(self.state), path, "1", "0", folder], env=env, timeout=300)
        page_files = sorted(folder.glob("page-*.json"), key=lambda p: int(p.stem.split("-")[-1]))
        if not page_files:
            raise AgentError("PDF extraction returned no pages")
        if file_digest(path) != sha:
            raise AgentError("PDF changed during registration")
        with self.db:
            self.db.execute("insert into sources values(?,?,?,?,?,?,?)", (source_id, sha, str(path), title, rights, len(page_files), now()))
            for page_file in page_files:
                page = json.loads(page_file.read_text())
                self.db.execute("insert into pages values(?,?,?,?,?)", (source_id, page["page"], page["pageLabel"], page["text"], digest(page["text"])))
                self.db.execute("insert into page_search values(?,?,?)", (source_id, page["page"], page["text"]))
            self.audit("source_registered", {"sourceID": source_id, "sha256": sha, "pages": len(page_files), "rights": rights})
        return dict(self.db.execute("select * from sources where id=?", (source_id,)).fetchone())

    def source(self, value):
        result = self.db.execute("select * from sources where id=? or sha256=?", (value, value)).fetchone()
        if not result:
            raise AgentError("Unknown source ID/hash")
        return result

    def enqueue(self, source_id, pages):
        source = self.source(source_id)
        added = 0
        with self.db:
            for page in sorted(set(pages)):
                if not 1 <= page <= source["page_count"]:
                    raise AgentError("Page outside registered PDF")
                job_id = "job:" + digest(f"{source['id']}:{page}:{PROMPT_REVISION}")[:24]
                added += self.db.execute("insert or ignore into jobs(id,source_id,page,prompt_version,status) values(?,?,?,?,'queued')",
                    (job_id, source["id"], page, PROMPT_REVISION)).rowcount
            self.audit("pages_enqueued", {"sourceID": source["id"], "pages": sorted(set(pages)), "added": added})
        return added

    def finish(self, job, result):
        pages = {row["page"]: row["text"] for row in self.db.execute(
            "select page,text from pages where source_id=? and page between ? and ?",
            (job["source_id"], max(1, job["page"]-1), job["page"]+1))}
        exact_keys(result, {"entries", "skipped"})
        if not isinstance(result["entries"], list) or not isinstance(result["skipped"], list) or len(result["entries"]) > 150:
            raise AgentError("Malformed or excessive model response")
        valid, rejected = [], []
        for index, entry in enumerate(result["entries"]):
            try:
                entry, warnings = prepare_review_entry(entry)
                validate_entry(entry, pages, job["page"])
                valid.append((entry, warnings))
            except (AgentError, TypeError, KeyError, ValueError) as e:
                rejected.append({"index": index, "reason": str(e)})
        with self.db:
            for entry, warnings in valid:
                # Keep legacy identities, but distinguish separately printed
                # homographs without overwriting an earlier extraction.
                identity = {k: entry[k] for k in ("root", "lemma", "formNumber", "vowelClass")}
                if warnings: identity["reviewWarnings"] = warnings
                cid = "candidate:" + digest(job["source_id"] + packed(identity))[:28]
                payload = packed(entry)
                old = self.db.execute("select payload,page from candidates where id=?", (cid,)).fetchone()
                related = None
                if old and old["payload"] != payload:
                    previous = json.loads(old["payload"])
                    occurrence = lambda page, item: [page, normalized(item["headwordQuote"]), normalized(item["transliteration"])]
                    if occurrence(old["page"], previous) == occurrence(job["page"], entry):
                        rejected.append({"candidateID": cid, "reason": "Conflicting extraction of an existing candidate; retained original"})
                        continue
                    related = cid
                    cid = "candidate:" + digest(job["source_id"] + packed(identity) + packed(occurrence(job["page"], entry)))[:28]
                    variant = self.db.execute("select payload from candidates where id=?", (cid,)).fetchone()
                    if variant and variant["payload"] != payload:
                        rejected.append({"candidateID": cid, "reason": "Conflicting extraction of a source occurrence; retained original"})
                        continue
                self.db.execute("insert or ignore into candidates(id,job_id,source_id,page,root,lemma,form,payload,search_text) values(?,?,?,?,?,?,?,?,?)",
                    (cid, job["id"], job["source_id"], job["page"], entry["root"], entry["lemma"], entry["formNumber"], payload,
                     " ".join([entry["root"], entry["lemma"], *[s["gloss"] for s in entry["senses"]]])))
                if related:
                    self.db.execute("insert or ignore into candidate_relations values(?,?,?)",(cid,related,"Distinct printed headword occurrence or reading"))
                for warning in warnings:
                    self.db.execute("insert or ignore into candidate_warnings values(?,?,?,?)",(cid,warning["field"],packed(warning["proposal"]),warning["reason"]))
            self.db.execute("update jobs set status='completed',finished_at=?,rejections=?,result_sha256=?,error=null where id=?",
                (now(), packed(rejected), digest(packed(result)), job["id"]))
            self.audit("job_completed", {"jobID": job["id"], "validEntries": len(valid), "rejections": rejected, "skipped": result["skipped"]})
        return {"jobID": job["id"], "validEntries": len(valid), "rejections": rejected, "skipped": result["skipped"]}

    def run(self, limit, timeout=240):
        if limit < 1 or limit > 100:
            raise AgentError("Use a bounded batch of 1 to 100 pages")
        lock = (self.state / "worker.lock").open("w")
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            raise AgentError("A content worker already holds this local store")
        failures = 0
        with lock:
            # Exclusive OS lock is authoritative: an earlier running job with no
            # owner was interrupted. Requeue it, without resetting completed jobs.
            with self.db:
                self.db.execute("update jobs set status='queued',error='Recovered interrupted worker' where status='running'")
            for _ in range(limit):
                job = self.db.execute("select * from jobs where status='queued' order by rowid limit 1").fetchone()
                if not job:
                    break
                source = self.source(job["source_id"])
                folder = self.state / "jobs" / job["id"].replace(":", "-")
                folder.mkdir(parents=True, exist_ok=True)
                with self.db:
                    self.db.execute("update jobs set status='running',attempts=attempts+1,started_at=? where id=?", (now(), job["id"]))
                try:
                    if file_digest(source["path"]) != source["sha256"]:
                        raise AgentError("Registered PDF bytes changed; register it as a new source")
                    first, last = max(1, job["page"]-1), min(source["page_count"], job["page"]+1)
                    checked([pdf_tool(self.state), source["path"], first, last, folder],
                        env=dict(os.environ, AWZAAN_PDF_RENDER="1"), timeout=120)
                    context = [json.loads((folder / f"page-{n}.json").read_text()) for n in range(first, last+1)]
                    result = codex_extract(folder, context, job["page"], timeout)
                    print(packed(self.finish(job, result)), flush=True)
                except (AgentError, subprocess.TimeoutExpired, OSError, ValueError) as e:
                    with self.db:
                        self.db.execute("update jobs set status='failed',finished_at=?,error=? where id=?", (now(), str(e)[:6000], job["id"]))
                        self.audit("job_failed", {"jobID": job["id"], "error": str(e)[:3000]})
                    failures += 1
                    print(packed({"jobID": job["id"], "error": str(e)}), flush=True)
        if failures: raise AgentError(f"{failures} page job(s) failed; inspect status and retry explicitly")

    def coverage(self, prompt_version=PROMPT_REVISION):
        """Snapshot coverage without counting old-prompt jobs as new-page work."""
        with contextlib.closing(sqlite3.connect(self.state / "content.sqlite3")) as db:
            db.row_factory = sqlite3.Row
            db.execute("begin")
            tables = {r[0] for r in db.execute("select name from sqlite_master where type='table'")}
            skips = {}
            for event in db.execute("select detail from audit where event='job_completed' order by id"):
                detail = json.loads(event[0])
                skips[detail['jobID']] = detail.get('skipped', [])
            sources = []
            for source in db.execute("select * from sources order by id"):
                jobs = {r['page']: r for r in db.execute(
                    "select * from jobs where source_id=? and prompt_version=?", (source['id'], prompt_version))}
                counts = {status: sum(j['status'] == status for j in jobs.values())
                          for status in ('completed', 'running', 'queued', 'failed')}
                missing = sorted(set(range(1, source['page_count'] + 1)) - jobs.keys())
                unresolved = [{'page': page, 'jobID': job['id'], 'error': job['error'],
                               'rejections': json.loads(job['rejections'] or '[]')}
                              for page, job in sorted(jobs.items())
                              if job['status'] == 'failed' or json.loads(job['rejections'] or '[]')]
                skipped = [{'page': page, 'reasons': skips[job['id']]}
                           for page, job in sorted(jobs.items()) if skips.get(job['id'])]
                candidates = list(db.execute("select * from candidates where source_id=?", (source['id'],)))
                sources.append(dict(sourceID=source['id'], sourceSHA256=source['sha256'],
                    registeredPages=source['page_count'], currentPromptPages=counts,
                    missingPages=missing, extractionPassFinished=counts['completed'] == source['page_count'],
                    unresolvedPages=unresolved, skippedMaterial=skipped,
                    candidateCount=len(candidates), distinctRoots=len({r['root'] for r in candidates}),
                    localDecisionCounts={d: sum(r['decision'] == d for r in candidates)
                                         for d in ('pending', 'accepted', 'rejected')}))
            receipts = db.execute('select count(*) from review_receipts').fetchone()[0] if 'review_receipts' in tables else 0
            return dict(generatedAt=now(), promptVersion=prompt_version, sources=sources,
                oldPromptJobCount=db.execute('select count(*) from jobs where prompt_version!=?', (prompt_version,)).fetchone()[0],
                localSubmissionReceiptCount=receipts,
                limits='Page completion does not establish exhaustive lexical coverage. Skips and unresolved items need inspection. Local receipts are not a live server audit; local candidate acceptance is not hosted expert approval.')

    def review(self, cid, decision, reviewer, note):
        if not reviewer.strip() or not note.strip():
            raise AgentError("Review requires reviewer identity and a note")
        with self.db:
            if self.db.execute("update candidates set decision=?,reviewer=?,reviewed_at=?,review_note=? where id=?",
                (decision, reviewer, dt.date.today().isoformat(), note, cid)).rowcount != 1:
                raise AgentError("Unknown candidate ID")
            self.audit("candidate_reviewed", {"candidateID": cid, "decision": decision, "reviewer": reviewer, "note": note})

    def document(self, base, include_pending=False, extra_metadata=None):
        document = json.loads(packed(base))
        if document.get("schemaVersion") != 2:
            raise AgentError("Base must be a validated version 2 lexical document")
        metadata = document.setdefault("metadata", {"schemaVersion": 1, "terms": [], "assertions": []})
        roots = {"".join(x["consonants"]): x for x in document["roots"]}
        source_ids = {x["id"] for x in document["sources"]}
        for row in self.db.execute("select * from candidates where decision='accepted' or (? and decision='pending') order by id", (include_pending,)):
            source = self.source(row["source_id"])
            entry = json.loads(row["payload"])
            if source["id"] not in source_ids:
                document["sources"].append(dict(id=source["id"], title=source["title"], url="urn:sha256:"+source["sha256"],
                    reuseStatus=source["rights"], snapshot=source["sha256"],
                    note="User-provided PDF. Edition and redistribution rights not established by extraction. Page references are one-based PDF positions; printed labels are recorded separately."))
                source_ids.add(source["id"])
            def citation(page, coverage, quote):
                label = self.db.execute("select label from pages where source_id=? and page=?", (source["id"], page)).fetchone()["label"]
                return dict(sourceID=source["id"], locator=f"PDF page {page}; printed label {label}", coverage=coverage,
                    accessedAt=source["registered_at"][:10], note="Extracted evidence: " + quote)
            review = dict(status="approved", reviewerID=row["reviewer"], reviewedAt=row["reviewed_at"], note=row["review_note"]) if row["decision"] == "accepted" else dict(PENDING)
            root = roots.get(entry["root"])
            if root is None:
                root = dict(id="root:"+entry["root"], consonants=list(entry["root"]), aliases=[],
                    transliteration=entry["transliteration"], title=entry["senses"][0]["gloss"],
                    note="PDF-derived draft; awaiting Arabic editorial review.",
                    citations=[citation(row["page"], "root", entry["headwordQuote"])], review=review)
                document["roots"].append(root)
                roots[entry["root"]] = root
            lexeme_id = "lexeme:" + row["id"]
            if any(x["id"] == lexeme_id for x in document["lexemes"]):
                continue
            lexical_citation = citation(row["page"], "lexeme", entry["headwordQuote"])
            lexeme = dict(id=lexeme_id, rootID=root["id"], formNumber=entry["formNumber"], lemma=entry["lemma"],
                transliteration=entry["transliteration"], attestation="attested" if row["decision"] == "accepted" else "unverified",
                citations=[lexical_citation], review=review, note=source["title"] + f" · PDF page {row['page']}. Draft; Arabic review pending. " + entry["notes"])
            if entry["vowelClass"] is not None:
                lexeme["vowelClass"] = entry["vowelClass"]
            document["lexemes"].append(lexeme)
            for sense in entry["senses"]:
                sense_id = "sense:" + row["id"] + ":" + digest(sense["gloss"])[:12]
                document["senses"].append(dict(id=sense_id, lexemeID=lexeme_id, revision=1, language="en", gloss=sense["gloss"],
                    variety="unspecified", register="unspecified", prepositions=[],
                    citations=[citation(sense["evidencePage"], "sense", sense["evidenceQuote"])], review=review))
                for tag in sense["tags"]:
                    term = {k: tag[k] for k in ("dimension", "label")}; term["id"] = tag["termID"]
                    old = next((x for x in metadata["terms"] if x["id"] == term["id"]), None)
                    if old and (old["dimension"], old["label"]) != (term["dimension"], term["label"]):
                        raise AgentError("Conflicting taxonomy labels require explicit reconciliation")
                    if old is None:
                        metadata["terms"].append(term)
                    metadata["assertions"].append(dict(id="metadata:"+digest(sense_id+term["id"])[:28], targetKind="sense", targetID=sense_id,
                        termID=term["id"], origin="modelProposed", confidence=tag["confidence"],
                        citations=[citation(tag["evidencePage"], "metadata", tag["evidenceQuote"])], review=dict(PENDING),
                        details=dict(extractorVersion=VERSION, evidenceQuote=tag["evidenceQuote"], pdfPage=tag["evidencePage"])))
            # Preserve the written headword, not an invented fully vocalized paradigm.
            document["inflectedForms"].append(dict(id="inflection:"+row["id"]+":perfect-3ms", lexemeID=lexeme_id,
                features=dict(aspect="perfect", mood="notApplicable", voice="active", person="third", number="singular", gender="masculine"),
                status="available", variants=[dict(text=entry["lemma"], label="Written source headword; review vowel marks")], origin="imported",
                citations=[citation(row["page"], "inflection", entry["headwordQuote"])], review=review))
        packages = [json.loads(row[0]) for row in self.db.execute("select payload from metadata_packages order by id")]
        if extra_metadata is not None: packages.append(extra_metadata)
        for package in packages:
            if set(package)-{"schemaVersion","sources","terms","assertions"} or package.get("schemaVersion") != 1:
                raise AgentError("Unsupported metadata package")
            for collection, target in (("sources",document["sources"]),("terms",metadata["terms"]),("assertions",metadata["assertions"])):
                for item in package.get(collection,[]):
                    if not isinstance(item,dict) or not isinstance(item.get("id"),str): raise AgentError("Metadata items need stable IDs")
                    old = next((x for x in target if x["id"]==item["id"]),None)
                    if old is None: target.append(item)
                    elif collection=="terms" and all(old.get(k)==item.get(k) for k in ("id","dimension","label")):
                        if "description" in item and "description" not in old:old["description"]=item["description"]
                    elif old!=item: raise AgentError("Conflicting source/claim ID; use a new revision ID instead of replacing evidence")
        for collection in COLLECTIONS:
            document[collection].sort(key=lambda x: x.get("id", x.get("rootID", "")+str(x.get("formNumber", ""))))
        metadata["terms"].sort(key=lambda x: x["id"])
        metadata["assertions"].sort(key=lambda x: x["id"])
        document["datasetVersion"] = "agent-" + digest(packed({k:v for k,v in document.items() if k != "datasetVersion"}))[:16]
        return document

    def export(self, base_path, output, include_pending=False):
        validator = lexicon_tool(self.state)
        checked([validator, "validate", base_path], timeout=60)
        document = self.document(json.loads(Path(base_path).read_text()), include_pending)
        output = Path(output).resolve()
        with tempfile.TemporaryDirectory(dir=self.state) as folder:
            candidate = Path(folder) / "lexicon.json"
            atomic_json(candidate, document)
            checked([validator, "validate", candidate], timeout=60)
            projection = Path(folder) / "preview-data.json"
            checked([validator, "project", candidate, projection], timeout=60)
            # Validate everything before replacing either destination. Keep a
            # byte-exact backup when writing a real existing dictionary.
            if output.exists() and output.read_bytes() != candidate.read_bytes():
                backup = self.state / "backups" / (digest(output.read_bytes())+".json")
                if not backup.exists(): atomic_json(backup, json.loads(output.read_text()))
            atomic_json(output, document)
            atomic_bytes(output.with_name("preview-data.json"), projection.read_bytes())
        with self.db:
            self.audit("document_exported", {"path": str(output), "datasetVersion": document["datasetVersion"], "includePending": include_pending})
        return {"output": str(output), "datasetVersion": document["datasetVersion"],
                "roots": len(document["roots"]), "lexemes": len(document["lexemes"]), "senses": len(document["senses"])}


    def add_metadata(self, package_path, base_path):
        package=json.loads(Path(package_path).read_text())
        document=self.document(json.loads(Path(base_path).read_text()),True,extra_metadata=package)
        with tempfile.TemporaryDirectory(dir=self.state) as folder:
            path=Path(folder)/"metadata-check.json";atomic_json(path,document)
            checked([lexicon_tool(self.state),"validate",path],timeout=60)
        identifier="metadata-package:"+digest(packed(package))
        with self.db:
            self.db.execute("insert or ignore into metadata_packages values(?,?,?)",(identifier,packed(package),now()))
            self.audit("metadata_added",{"packageID":identifier})
        return {"packageID":identifier,"claims":len(package.get("assertions",[]))}

    def publish(self, base_path, include_pending=False):
        staged=self.state/"publication"/"lexicon.json"
        summary=self.export(base_path,staged,include_pending)
        targets={REPO/"ArabicRootTranslator/ArabicRootTranslator/roots.json":staged.read_bytes(),
                 REPO/"prototype/preview-data.json":staged.with_name("preview-data.json").read_bytes()}
        previous={path:path.read_bytes() for path in targets}
        # Retain exact pre-publication bytes. On an ordinary write failure,
        # restore both targets; a process crash can be recovered from backups.
        for path,content in previous.items():
            atomic_bytes(self.state/"backups"/(path.name+"."+digest(content)+".bak"),content)
        try:
            for path,content in targets.items():atomic_bytes(path,content)
        except BaseException:
            for path,content in previous.items():atomic_bytes(path,content)
            raise
        with self.db:self.audit("app_published",summary)
        return summary|{"appResourceUpdated":True,"browserProjectionUpdated":True}



def exact_keys(value, keys):
    if not isinstance(value, dict) or set(value) != keys:
        raise AgentError("Unexpected/missing structured extraction fields")


def text(value, name, maximum=4000):
    if not isinstance(value, str) or not value.strip() or len(value) > maximum:
        raise AgentError("Invalid " + name)


def evidence(page, quote, pages):
    if type(page) is not int or page not in pages:
        raise AgentError("Evidence points outside supplied source pages")
    text(quote, "evidence quote")
    if normalized(quote) not in normalized(pages[page]):
        raise AgentError("Evidence quote is absent from the registered source text")


def prepare_review_entry(value):
    """Preserve lexical evidence when optional morphology needs human review."""
    if not isinstance(value, dict): return value, []
    vowels=value.get("vowelClass")
    if (value.get("formNumber")==1 and isinstance(vowels,dict) and set(vowels)=={"perfect","imperfect"}
        and all(isinstance(v,str) and v in {"a","i","u"} for v in vowels.values())
        and (vowels["perfect"],vowels["imperfect"]) not in {("a","u"),("a","i"),("a","a"),("i","a"),("i","i"),("u","u")}):
        entry=copy.deepcopy(value);entry["vowelClass"]=None
        return entry,[{"field":"vowelClass","proposal":vowels,"reason":"Extracted pair does not fit supported regular Form I classes; expert review required. No regular class assigned."}]
    return value,[]


def validate_entry(entry, pages, target):
    exact_keys(entry, {"root", "lemma", "transliteration", "formNumber", "headwordQuote", "vowelClass", "senses", "notes"})
    root = entry["root"]
    if not isinstance(root, str) or len(root) != 3 or not set(root) <= RADICALS:
        raise AgentError("Not a canonical triliteral root")
    for name in ("lemma", "headwordQuote"):
        text(entry[name], name)
    if not isinstance(entry["transliteration"], str) or len(entry["transliteration"]) > 4000:
        raise AgentError("Invalid transliteration")
    if type(entry["formNumber"]) is not int or not 1 <= entry["formNumber"] <= 10:
        raise AgentError("Invalid verb form")
    evidence(target, entry["headwordQuote"], pages)
    if normalized(entry["lemma"]) not in normalized(entry["headwordQuote"]):
        raise AgentError("Lemma not actually written in the quoted headword")
    if not isinstance(entry["notes"], str) or len(entry["notes"]) > 6000:
        raise AgentError("Invalid notes")
    vowels = entry["vowelClass"]
    if vowels is not None:
        exact_keys(vowels, {"perfect", "imperfect"})
        if entry["formNumber"] != 1 or (vowels["perfect"], vowels["imperfect"]) not in {("a","u"),("a","i"),("a","a"),("i","a"),("i","i"),("u","u")}:
            raise AgentError("Invalid explicit Form I vowel class")
    if not isinstance(entry["senses"], list) or not 1 <= len(entry["senses"]) <= 60:
        raise AgentError("Missing/excessive senses")
    seen = set()
    for sense in entry["senses"]:
        exact_keys(sense, {"gloss", "evidencePage", "evidenceQuote", "tags"})
        text(sense["gloss"], "gloss", 1200)
        if normalized(sense["gloss"]) in seen: raise AgentError("Duplicate sense in one candidate")
        seen.add(normalized(sense["gloss"]))
        evidence(sense["evidencePage"], sense["evidenceQuote"], pages)
        if not isinstance(sense["tags"], list) or len(sense["tags"]) > 20:
            raise AgentError("Invalid metadata tags")
        tag_ids = set()
        for tag in sense["tags"]:
            exact_keys(tag, {"termID", "dimension", "label", "evidencePage", "evidenceQuote", "confidence"})
            text(tag["label"], "tag label", 120)
            if not re.fullmatch(r"[a-z][a-z0-9._-]{0,63}", tag["dimension"]) or not re.fullmatch(re.escape(tag["dimension"])+r":[a-z0-9._-]+", tag["termID"]):
                raise AgentError("Invalid namespaced metadata dimension/term")
            if tag["termID"] in tag_ids: raise AgentError("Duplicate metadata claim")
            tag_ids.add(tag["termID"])
            if tag["dimension"] == "frequency": raise AgentError("Frequency claims need a separate corpus observation, not PDF/model inference")
            if type(tag["confidence"]) not in (int,float) or not math.isfinite(tag["confidence"]) or not 0 <= tag["confidence"] <= 1:
                raise AgentError("Invalid metadata confidence")
            evidence(tag["evidencePage"], tag["evidenceQuote"], pages)


def codex_extract(folder, pages, target, timeout):
    prompt = (HERE / "extract-prompt.txt").read_text() + "\nTARGET PAGE: " + str(target) + "\nSOURCE DATA:\n" + packed(pages)
    (folder / "prompt.txt").write_text(prompt)
    result_file = folder / "result.json"
    # No user config, plugins, MCP services, shell or browser tools are needed.
    # The model only emits data; this process owns validation and all writes.
    command = ["codex", "exec", "--ignore-user-config", "--ephemeral", "--skip-git-repo-check", "--sandbox", "read-only",
        "--cd", str(folder), "--output-schema", str(HERE / "extraction.schema.json"), "--output-last-message", str(result_file),
        "--json", "--color", "never", "--config", 'web_search="disabled"']
    for feature in ("apps", "plugins", "hooks", "shell_tool", "unified_exec", "browser_use", "computer_use", "image_generation", "view_image", "multi_agent", "code_mode_host"):
        command += ["--disable", feature]
    for page in pages:
        command += ["--image", str(folder / f"page-{page['page']}.png")]
    command += ["-"]
    allowed_env = {k:v for k,v in os.environ.items() if k in {"PATH","HOME","CODEX_HOME","LANG","LC_ALL","TMPDIR","SSL_CERT_FILE","SSL_CERT_DIR"}}
    with (folder / "events.jsonl").open("w") as out, (folder / "stderr.log").open("w") as err:
        result = subprocess.run(command, input=prompt, text=True, stdout=out, stderr=err, env=allowed_env, timeout=timeout)
    if result.returncode or not result_file.exists():
        raise AgentError("Codex extraction failed; inspect private job stderr/events (authentication, quota or schema failure). No entry published.")
    return json.loads(result_file.read_text())


def parse_pages(spec):
    result = []
    for token in spec.split(","):
        ends = token.split("-")
        if len(ends) == 1: result.append(int(ends[0]))
        elif len(ends) == 2:
            a,b = map(int, ends)
            if a > b: raise AgentError("Reversed page range")
            result.extend(range(a,b+1))
        else: raise AgentError("Invalid page range")
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--state", type=Path, default=REPO / ".content-agent")
    sub = parser.add_subparsers(dest="action", required=True)
    p = sub.add_parser("register");p.add_argument("pdf");p.add_argument("--title", required=True);p.add_argument("--rights", choices=["unresolved","referenceOnly","permissionRequired","projectOriginal"], default="unresolved")
    p = sub.add_parser("find");p.add_argument("query");p.add_argument("--source");p.add_argument("--limit", type=int, default=10)
    p = sub.add_parser("enqueue");p.add_argument("--source", required=True);p.add_argument("--pages", required=True)
    p = sub.add_parser("run");p.add_argument("--max-pages", type=int, default=3);p.add_argument("--timeout", type=int, default=240)
    p = sub.add_parser("retry");p.add_argument("job_id")
    p = sub.add_parser("review");p.add_argument("candidate_id");p.add_argument("--decision", choices=["accepted","rejected"], required=True);p.add_argument("--reviewer", required=True);p.add_argument("--note", required=True)
    p = sub.add_parser("export");p.add_argument("--base", type=Path, default=REPO/'data/seed/lexicon.json');p.add_argument("--output", type=Path, default=REPO/'data/agent/lexicon.json');p.add_argument("--include-pending", action="store_true")
    p = sub.add_parser("sync-sql");p.add_argument("document",type=Path);p.add_argument("--output",type=Path,required=True)
    p = sub.add_parser("publish");p.add_argument("--base",type=Path,default=REPO/'data/seed/lexicon.json');p.add_argument("--include-pending",action="store_true")
    p = sub.add_parser("add-metadata");p.add_argument("file",type=Path);p.add_argument("--base",type=Path,default=REPO/'data/seed/lexicon.json')
    p = sub.add_parser("candidates");p.add_argument("--root");p.add_argument("--term");p.add_argument("--limit", type=int, default=30)
    sub.add_parser("status")
    p = sub.add_parser("coverage");p.add_argument("--output",type=Path)
    args = parser.parse_args()
    try:
        store = Store(args.state)
        if args.action == "register": print(packed(store.register(args.pdf,args.title,args.rights)))
        elif args.action == "find":
            for row in store.db.execute("select source_id,page,snippet(page_search,2,'[',']','...',18) as excerpt from page_search where page_search match ? and (? is null or source_id=?) limit ?", (args.query,args.source,args.source,args.limit)):
                print(packed(dict(row)))
        elif args.action == "enqueue": print(packed({"addedJobs":store.enqueue(args.source,parse_pages(args.pages))}))
        elif args.action == "run": store.run(args.max_pages,args.timeout)
        elif args.action == "retry":
            with store.db:
                if store.db.execute("update jobs set status='queued',error=null where id=? and status='failed'",(args.job_id,)).rowcount != 1: raise AgentError("Only a failed job may be explicitly retried")
                store.audit("job_retried",{"jobID":args.job_id})
        elif args.action == "review":store.review(args.candidate_id,args.decision,args.reviewer,args.note)
        elif args.action == "export": print(packed(store.export(args.base,args.output,args.include_pending)))
        elif args.action == "sync-sql":
            checked([lexicon_tool(store.state),"validate",args.document],timeout=60)
            encoded=base64.b64encode(args.document.read_bytes()).decode("ascii")
            query="select lexicon_admin.import_document(convert_from(decode('"+encoded+"','base64'),'UTF8')::jsonb);\n"
            atomic_bytes(args.output,query.encode())
            print(packed({"output":str(args.output),"executed":False}))
        elif args.action == "publish":print(packed(store.publish(args.base,args.include_pending)))
        elif args.action == "add-metadata":print(packed(store.add_metadata(args.file,args.base)))
        elif args.action == "candidates":
            query = "select * from candidates where (? is null or root=?) and decision!='rejected' order by id limit ?"
            for row in store.db.execute(query,(args.root,args.root,args.limit)):
                item=dict(row);item['payload']=json.loads(item['payload'])
                if args.term and not any(t['termID']==args.term for s in item['payload']['senses'] for t in s['tags']):continue
                print(packed(item))
        elif args.action == "coverage":
            report=store.coverage()
            if args.output: atomic_json(args.output,report)
            else: print(json.dumps(report,ensure_ascii=False,indent=2))
        elif args.action == "status":
            print(packed({"state":str(store.state),"sources":store.db.execute('select count(*) from sources').fetchone()[0],
                "pages":store.db.execute('select count(*) from pages').fetchone()[0],
                "jobs":{r[0]:r[1] for r in store.db.execute('select status,count(*) from jobs group by status')},
                "candidates":{r[0]:r[1] for r in store.db.execute('select decision,count(*) from candidates group by decision')}}))
    except (AgentError,ValueError,OSError,sqlite3.Error,subprocess.TimeoutExpired) as e:
        print(str(e),file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
