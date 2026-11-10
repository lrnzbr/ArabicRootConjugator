#!/usr/bin/env python3
"""Small pinned Wiktionary pilot. No template execution or general morphology."""
import argparse
import csv
import hashlib
import html
import io
import json
from pathlib import Path
import re
import subprocess
import tempfile
import urllib.parse
import urllib.request

REPO = Path(__file__).resolve().parents[1]
PILOT = REPO / "data/pilot"
LICENSE_URL = "https://creativecommons.org/licenses/by-sa/4.0/"
LICENSE_TEXT_URL = LICENSE_URL + "legalcode.txt"
ROMAN = ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"]
RADICALS = set("ءبتثجحخدذرزسشصضطظعغفقكلمنهوي")
PENDING = {"status": "needsReview"}

class ImportProblem(ValueError):
    pass

def packed(value):
    return (json.dumps(value, ensure_ascii=False, indent=2, sort_keys=True) + "\n").encode()

def digest(data):
    return hashlib.sha256(data).hexdigest()

def snapshot_page(page, spec):
    """Keep only one Arabic verb block, never quotations or other languages."""
    revision = page["revisions"][0]
    text = revision["slots"]["main"]["content"]
    if page["title"] != spec["title"] or page["pageid"] != spec["pageID"] or revision["revid"] != spec["revisionID"]:
        raise ImportProblem("Page identity differs from the pinned manifest")
    if hashlib.sha1(text.encode()).hexdigest() != spec["revisionSHA1"] or revision["sha1"] != spec["revisionSHA1"]:
        raise ImportProblem("Full page revision hash differs from manifest")
    language, etymology, root, pronunciation = None, "", None, None
    verb_ordinal, active, selected = 0, False, None
    for line in text.splitlines():
        heading = re.fullmatch(r"(={2,6})([^=]+)\1\s*", line)
        if heading:
            level, title = len(heading[1]), heading[2].strip()
            active = False
            if level == 2:
                language, etymology, root, pronunciation, verb_ordinal = title, "", None, None, 0
            elif language == "Arabic" and title.startswith("Etymology"):
                etymology, pronunciation, verb_ordinal = title, None, 0
            if language == "Arabic" and title == "Verb":
                verb_ordinal += 1
                if etymology == spec["selector"]["etymology"] and verb_ordinal == spec["selector"]["verbOrdinal"]:
                    if selected is not None:
                        raise ImportProblem("Ambiguous selected verb section")
                    selected = dict(rootEvidence=root, pronunciationEvidence=pronunciation, headwordEvidence=None, definitionLines=[])
                    active = True
            continue
        if language != "Arabic":
            continue
        if re.search(r"\{\{ar-rootbox\|", line):
            root = line.strip()
        if re.search(r"\{\{ar-pr\|", line):
            pronunciation = line.strip()
        if active:
            if re.search(r"\{\{ar-verb\|", line):
                if selected["headwordEvidence"] is not None:
                    raise ImportProblem("Multiple verb headword templates in one block")
                selected["headwordEvidence"] = line.strip()
            if line.startswith("# "):
                selected["definitionLines"].append(line[2:].strip())
    if selected is None:
        raise ImportProblem("Selected Arabic verb section does not exist")
    return dict(snapshotVersion=1, title=page["title"], pageID=page["pageid"], revisionID=revision["revid"],
                revisionSHA1=revision["sha1"], revisionTimestamp=revision["timestamp"], selector=spec["selector"], **selected)

def render_gloss(raw):
    """Known display-only templates; unfamiliar markup goes to the review queue."""
    labels, usage = [], []
    def split_args(text):
        pieces, start, depth = [], 0, 0
        for i in range(len(text)):
            if text[i:i+2] == "{{": depth += 1
            elif text[i:i+2] == "}}": depth -= 1
            elif text[i] == "|" and depth == 0:
                pieces.append(text[start:i]); start = i + 1
        pieces.append(text[start:])
        return pieces
    def render(text):
        output, cursor = "", 0
        while "{{" in text[cursor:]:
            start = text.index("{{", cursor)
            output += text[cursor:start]
            end, depth = start + 2, 1
            while end < len(text) and depth:
                if text[end:end+2] == "{{": depth += 1; end += 2
                elif text[end:end+2] == "}}": depth -= 1; end += 2
                else: end += 1
            if depth: raise ImportProblem("Unbalanced definition template")
            parts = split_args(text[start+2:end-2]); name, args = parts[0], parts[1:]
            if name in ("lb", "label") and args and args[0] == "ar":
                labels.extend(args[1:]); replacement = ""
            elif name == "qualifier" and len(args) == 1:
                replacement = "(" + render(args[0]) + ")"
            elif name in ("m", "l") and len(args) == 2 and args[0] == "ar":
                replacement = args[1]
            elif name == "+obj" and len(args) == 2 and args[0] == "ar":
                usage.append(args[1]); replacement = ""
            else:
                raise ImportProblem("Unsupported definition template: " + name)
            output += replacement; cursor = end
        output += text[cursor:]
        return output
    result = render(raw)
    result = re.sub(r"\[\[([^\[\]]+)\]\]", lambda m: m[1].split("|")[-1], result)
    result = html.unescape(result.replace("'''", "").replace("''", ""))
    result = re.sub(r"\s+", " ", result).strip()
    if not result or re.search(r"\{\{|\}\}|\[\[|\]\]|<|>|https?://", result):
        raise ImportProblem("Unresolved or unsupported definition markup")
    return result, labels, usage

def parse_snapshot(snapshot, spec):
    if (snapshot["revisionID"], snapshot["pageID"], snapshot["title"], snapshot["selector"], snapshot["revisionSHA1"]) != (spec["revisionID"], spec["pageID"], spec["title"], spec["selector"], spec["revisionSHA1"]):
        raise ImportProblem("Snapshot identity differs from manifest")
    root_match = re.search(r"\{\{ar-rootbox\|([^|{}]+)\}\}", snapshot["rootEvidence"] or "")
    root = root_match[1].split() if root_match else []
    if len(root) != 3 or any(c not in RADICALS for c in root) or root != list(spec["expectedRoot"]):
        raise ImportProblem("Missing or mismatched explicit root relationship")
    pronunciation = re.search(r"\{\{ar-pr\|([^|{}]+)", snapshot["pronunciationEvidence"] or "")
    if not pronunciation or "," in pronunciation[1]:
        raise ImportProblem("No single explicit vocalized lemma; template expansion or editorial review required")
    lemma = pronunciation[1]
    if lemma != spec["expectedLemma"]:
        raise ImportProblem("Lemma differs from manifest")
    headword = re.search(r"\{\{ar-verb\|([^|{}]+)\}\}", snapshot["headwordEvidence"] or "")
    if not headword:
        raise ImportProblem("No supported Arabic verb headword")
    match = re.match(r"^(VIII|VII|III|VI|IV|IX|II|X|V|I)(?:/([aiu])~([aiu]))?(?=\.|$)", headword[1])
    if not match or ROMAN.index(match[1])+1 != spec["expectedForm"]:
        raise ImportProblem("Unsupported form or ambiguous vowel class")
    senses, deferred = [], []
    for raw in snapshot["definitionLines"]:
        try:
            gloss, labels, usage = render_gloss(raw)
            # A heading introducing nested senses is not a standalone meaning.
            if gloss.endswith(":"): raise ImportProblem("Nested sense group requires editorial handling")
            senses.append(dict(raw=raw, gloss=gloss, labels=labels, usage=usage))
        except ImportProblem as e:
            deferred.append(dict(raw=raw, reason=str(e)))
    if not senses:
        raise ImportProblem("No supported standalone senses")
    head_labels = re.findall(r"\{\{tlb\|ar\|([^{}]+)\}\}", snapshot["headwordEvidence"])
    return dict(root=root, lemma=lemma, form=spec["expectedForm"], headLabels=[label for group in head_labels for label in group.split("|")],
                vowelClass=dict(perfect=match[2], imperfect=match[3]) if match[2] else None,
                senses=senses, deferred=deferred, upstreamVerbSpec=headword[1])

def build(manifest, raw_dir):
    keys = [e["key"] for e in manifest["entries"]]
    if len(keys) != len(set(keys)) or any(not re.fullmatch(r"[A-Za-z0-9-]+", key) for key in keys):
        raise ImportProblem("Duplicate or unsafe manifest entry key")
    document = dict(schemaVersion=2, datasetVersion=manifest["datasetVersion"], sources=[], roots=[], formAvailability=[], lexemes=[], senses=[], inflectedForms=[], examples=[], proposals=[])
    queue, records, attributions, roots = [], [], [], {}
    for spec in manifest["entries"]:
        path = raw_dir / (spec["key"] + ".json")
        payload = path.read_bytes()
        if digest(payload) != spec["snapshotSHA256"]:
            raise ImportProblem("Snapshot hash mismatch: " + spec["key"])
        snapshot = json.loads(payload)
        source_id = f"source:wiktionary:{spec['pageID']}:{spec['revisionID']}"
        url = "https://en.wiktionary.org/w/index.php?" + urllib.parse.urlencode(dict(title=spec["title"],oldid=spec["revisionID"]))
        credit = f"Wiktionary contributors, {spec['title']}, revision {spec['revisionID']}"
        # Deferred excerpts are still distributed in raw/ and need attribution.
        if not any(c["sourceID"] == source_id for c in attributions):
            attributions.append(dict(sourceID=source_id,title=spec["title"],url=url,historyURL="https://en.wiktionary.org/w/index.php?"+urllib.parse.urlencode(dict(title=spec["title"],action="history")),attribution=credit,license="CC-BY-SA-4.0",licenseURL=LICENSE_URL,revisionSHA1=spec["revisionSHA1"],snapshotSHA256=spec["snapshotSHA256"]))
        try: parsed = parse_snapshot(snapshot, spec)
        except ImportProblem as e:
            queue.append(dict(entry=spec["key"], status="deferred", sourceURL=url, reason=str(e)))
            continue
        if not any(s["id"] == source_id for s in document["sources"]):
            document["sources"].append(dict(id=source_id,title=credit,url=url,licenseIdentifier="CC-BY-SA-4.0",licenseURL=LICENSE_URL,reuseStatus="licensedWithConditions",attribution=credit,snapshot=str(spec["revisionID"]),note="Adapted Arabic verb definitions: wiki links and display markup removed; usage labels and argument frames retained in review.json. Transliteration is a local draft. Quotations, audio and generated tables excluded."))
        def citation(coverage, locator):
            return dict(sourceID=source_id,locator=locator,coverage=coverage,accessedAt=manifest["accessedAt"],note="Pinned Arabic verb section; evidence supplied for review, not editorial approval.")
        root_key = "".join(parsed["root"]); root_id = "root:"+root_key
        if root_key not in roots:
            root = dict(id=root_id,consonants=parsed["root"],aliases=spec.get("aliases",[]),transliteration=spec["rootTransliteration"],title=spec["rootTitle"],note="Imported dictionary pilot. Root title and transliteration are local drafts; Arabic variety and content review remain pending.",citations=[],review=PENDING.copy())
            roots[root_key] = root; document["roots"].append(root)
            for n in range(1,11):
                document["formAvailability"].append(dict(rootID=root_id,formNumber=n,status="unknown",citations=[],review=PENDING.copy(),note="Dictionary evidence has not received Arabic editorial review; omitted forms are not declared impossible."))
        roots[root_key]["citations"].append(citation("root","Arabic / ar-rootbox"))
        lexeme_id = "lexeme:wiktionary:"+spec["key"]
        lexeme = dict(id=lexeme_id,rootID=root_id,formNumber=parsed["form"],lemma=parsed["lemma"],transliteration=spec["transliteration"],attestation="unverified",citations=[citation("lexeme",spec["selector"]["etymology"]+" / Arabic verb headword")],review=PENDING.copy(),note="Imported from a pinned Wiktionary Arabic verb section. Definitions are adapted; local transliteration, language variety and usage require editorial review. Inflection tables have not been imported.")
        if parsed["vowelClass"]: lexeme["vowelClass"] = parsed["vowelClass"]
        document["lexemes"].append(lexeme)
        for item in parsed["senses"]:
            sense_id = "sense:wiktionary:"+spec["key"]+":"+digest(item["raw"].encode())[:16]
            document["senses"].append(dict(id=sense_id,lexemeID=lexeme_id,revision=1,language="en",gloss=item["gloss"],variety="arabicUnspecified",register="unspecified",prepositions=[],citations=[citation("sense","Arabic / selected verb / "+item["raw"])],review=PENDING.copy()))
            records.append(dict(id=sense_id,entry=spec["key"],root=root_key,lemma=parsed["lemma"],form=parsed["form"],gloss=item["gloss"],upstreamLabels=parsed["headLabels"]+item["labels"],upstreamArgumentFrames=item["usage"],upstreamHeadword=snapshot["headwordEvidence"],upstreamVerbSpec=parsed["upstreamVerbSpec"],rawDefinition=item["raw"],sourceURL=url,reviewStatus="needsReview",checksNeeded=["Arabic variety and register","meaning and sense boundaries","lemma and local transliteration","usage labels and prepositions","learning example not yet authored"]))
        # Only the citation lemma is explicit here. Other cells remain missing.
        for suffix,aspect,mood,person in [("past-3ms","perfect","notApplicable","third"),("present-3ms","imperfect","indicative","third"),("imperative-2ms","imperative","notApplicable","second")]:
            available = aspect == "perfect"
            form = dict(id="inflection:wiktionary:"+spec["key"]+":"+suffix,lexemeID=lexeme_id,features=dict(aspect=aspect,mood=mood,voice="active",person=person,number="singular",gender="masculine"),status="available" if available else "notRecorded",variants=[dict(text=parsed["lemma"])] if available else [],origin="imported",citations=[citation("inflection","Arabic / dictionary citation lemma")] if available else [],review=PENDING.copy())
            if not available: form["reason"]="Paradigm not imported; no surface inferred from a template."
            document["inflectedForms"].append(form)
        for deferred in parsed["deferred"]:
            queue.append(dict(entry=spec["key"],status="deferredSense",sourceURL=url,**deferred))
    return document, dict(datasetVersion=manifest["datasetVersion"],records=records,queue=queue), attributions

def artifacts(manifest, raw_dir):
    document, review, credits = build(manifest, raw_dir)
    stream = io.StringIO(newline="")
    fields = ["id","root","lemma","form","gloss","sourceURL","reviewStatus","upstreamLabels","upstreamArgumentFrames","upstreamVerbSpec"]
    writer = csv.DictWriter(stream,fieldnames=fields,lineterminator="\n"); writer.writeheader()
    for record in review["records"]:
        row = {k:"; ".join(record[k]) if isinstance(record[k],list) else record[k] for k in fields}
        # A review worksheet must not turn source text into spreadsheet formulas.
        writer.writerow({k:("'"+str(v)) if str(v).lstrip().startswith(("=","+","-","@")) or str(v).startswith(("\t","\r")) else v for k,v in row.items()})
    paragraphs = ["# Wiktionary Pilot Attribution", "", "This pilot contains adapted text by Wiktionary contributors under CC BY-SA 4.0.", "", "License: " + LICENSE_URL, "Local license copy: licenses/CC-BY-SA-4.0.txt", "", "Changes: Arabic verb sections selected; wiki markup removed; labels and argument frames retained in review.json. Local root titles and transliteration were added as drafts. Quotations, audio and generated paradigms were excluded.", "", "Scope: the data and local data adaptations in data/pilot are distributed under CC BY-SA 4.0. This notice does not assign a license to application code, or to the separate original seed dictionary.", "", "All imported content awaits Arabic editorial review. The Arabic section label alone does not establish Modern Standard Arabic usage.", ""]
    for c in credits:
        paragraphs += ["- " + c["attribution"], "  Source: " + c["url"], "  Contributors and history: " + c["historyURL"], ""]
    outputs = {"lexicon.json":packed(document),"review.json":packed(review),"review.csv":stream.getvalue().encode(),"attribution.json":packed(credits),"NOTICE.md":"\n".join(paragraphs).encode()}
    credit_items = "".join('<li><a href="'+html.escape(c["url"],quote=True)+'">'+html.escape(c["attribution"])+ '</a> · <a href="'+html.escape(c["historyURL"],quote=True)+'">contributors and history</a></li>' for c in credits)
    credit_page = '<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Awzaan pilot dictionary credits</title><style>body{max-width:800px;margin:40px auto;padding:0 22px;background:#f7f6ef;color:#244a3c;font:16px/1.7 system-ui}li{margin:12px 0}a{color:inherit}</style><h1>Wiktionary pilot credits</h1><p>Adapted from text by Wiktionary contributors under <a href="'+LICENSE_URL+'">CC BY-SA 4.0</a>. <a href="licenses/CC-BY-SA-4.0.txt">Local license copy</a>.</p><p>Changes: selected Arabic verb sections, removed wiki markup, and kept source labels and argument frames in the review report. Root titles and transliteration are local drafts. Quotations, audio and generated tables are excluded.</p><p>This license applies to the imported pilot data and its adaptations, and does not assign a license to application code or the separate seed dictionary. All pilot content awaits Arabic editorial review.</p><ul>'+credit_items+'</ul><p><a href="../../prototype/?dataset=pilot">Return to the pilot explorer</a> · <a href="review.csv">Review worksheet</a></p></html>\n'
    outputs["credits.html"] = credit_page.encode()
    return outputs

def download(url):
    request=urllib.request.Request(url,headers={"User-Agent":"AwzaanPilot/0.1 (small pinned Arabic dictionary sample)"})
    with urllib.request.urlopen(request,timeout=30) as response:
        payload=response.read(2_000_001)
    if len(payload)>2_000_000: raise ImportProblem("Response exceeded pilot size limit")
    return payload

def fetch(manifest, raw_dir):
    # Revisions only: no latest-page fallback and no authentication or writes upstream.
    ids="|".join(str(e["revisionID"]) for e in manifest["entries"])
    query=urllib.parse.urlencode(dict(action="query",prop="revisions",revids=ids,rvprop="ids|timestamp|content|sha1",rvslots="main",format="json",formatversion="2"))
    response=json.loads(download("https://en.wiktionary.org/w/api.php?"+query))
    pages={p["pageid"]:p for p in response["query"]["pages"]}
    snapshots={}
    for spec in manifest["entries"]:
        payload=packed(snapshot_page(pages[spec["pageID"]],spec))
        if digest(payload)!=spec["snapshotSHA256"]: raise ImportProblem("Pinned excerpt changed: "+spec["key"])
        snapshots[spec["key"]+".json"]=payload
    raw_dir.mkdir(parents=True,exist_ok=True)
    for name,payload in snapshots.items():
        temp=raw_dir/(name+".tmp"); temp.write_bytes(payload); temp.replace(raw_dir/name)

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command",choices=["build","check","fetch"])
    parser.add_argument("--manifest",type=Path,default=PILOT/"manifest.json")
    parser.add_argument("--output",type=Path,default=PILOT)
    parser.add_argument("--validator",type=Path,help="Compiled Swift lexicon-tool; required for build")
    args=parser.parse_args(); manifest=json.loads(args.manifest.read_text())
    if manifest["manifestVersion"]!=1 or manifest["license"]!="CC-BY-SA-4.0": raise ImportProblem("Unsupported pilot manifest")
    license_path = args.manifest.parent/"licenses/CC-BY-SA-4.0.txt"
    if digest(license_path.read_bytes()) != manifest["licenseTextSHA256"]:
        raise ImportProblem("License text differs from its pinned digest")
    raw_dir=args.manifest.parent/"raw"
    if args.command=="fetch": fetch(manifest,raw_dir); return
    outputs=artifacts(manifest,raw_dir)
    if args.command=="check":
        for name,payload in outputs.items():
            if (args.output/name).read_bytes()!=payload: raise ImportProblem("Stale pilot output: "+name)
        print("PASS: pinned excerpts, deterministic pilot output and review artifacts")
    else:
        if not args.validator:
            raise ImportProblem("Build requires --validator; use bash scripts/pilot.sh build")
        # Validate and project in a temporary directory before replacing any output.
        with tempfile.TemporaryDirectory(prefix="juthoor-pilot-") as folder:
            stage=Path(folder); (stage/"lexicon.json").write_bytes(outputs["lexicon.json"])
            subprocess.run([str(args.validator),"validate",str(stage/"lexicon.json")],check=True)
            subprocess.run([str(args.validator),"project",str(stage/"lexicon.json"),str(stage/"preview-data.json")],check=True)
            outputs["preview-data.json"]=(stage/"preview-data.json").read_bytes()
        args.output.mkdir(parents=True,exist_ok=True)
        for name,payload in outputs.items():
            temp=args.output/(name+".tmp"); temp.write_bytes(payload); temp.replace(args.output/name)
        d=json.loads(outputs["lexicon.json"]); report=json.loads(outputs["review.json"])
        print(f"Pilot: {len(d['roots'])} roots, {len(d['lexemes'])} lexemes, {len(d['senses'])} senses; {len(report['queue'])} deferred items")

if __name__=="__main__":
    try: main()
    except (ImportProblem,KeyError,ValueError,OSError,subprocess.CalledProcessError) as error:
        raise SystemExit("Pilot import failed: "+str(error))
