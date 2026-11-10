"""Export the independent regression expectations as a human review worksheet."""
import csv
import io
import json
from pathlib import Path
import sys

root = Path(__file__).resolve().parents[1]
benchmark = json.loads((root / 'tests/fixtures/sound-form-i-benchmark.json').read_text())
stream = io.StringIO(newline='')
writer = csv.writer(stream, lineterminator='\n')
writer.writerow(['root', 'lemma', 'vowelClass', 'group', 'pronoun', 'expectedArabic', 'sourceURL', 'reviewStatus', 'reviewerID', 'reviewedAt', 'notes'])
for case in benchmark['cases']:
    for group, forms in case['groups'].items():
        for pronoun, arabic in forms.items():
            writer.writerow([case['root'], case['lemma'], case['perfect'] + '→' + case['imperfect'], group, pronoun, arabic, case['sourceURL'], 'needsReview', '', '', ''])
output = root / 'tests/fixtures/sound-form-i-review.csv'
payload = stream.getvalue().encode()
if '--check' in sys.argv:
    if output.read_bytes() != payload:
        raise SystemExit('Stale morphology review worksheet; run python3 scripts/export-morphology-review.py')
else:
    output.write_bytes(payload)
