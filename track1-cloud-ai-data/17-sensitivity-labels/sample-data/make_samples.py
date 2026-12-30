"""T1·17 · Makes every fake file the lab uses. Standard library only. Every name, number and result is invented.

  python make_samples.py                 -> patient-ids.csv and files/
  python make_samples.py --seed <dir>    -> also 60 matching + 160 non-matching .docx files for the trainable classifier
"""
import csv, random, sys, zipfile
from pathlib import Path
from xml.sax.saxutils import escape

HERE = Path(__file__).parent
W = 'xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"'
TYPES = ('<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
         '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
         '<Default Extension="xml" ContentType="application/xml"/><Override PartName="/word/document.xml" '
         'ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/></Types>')
RELS = ('<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/></Relationships>')


def docx(path, lines):
    body = "".join(f'<w:p><w:r><w:t xml:space="preserve">{escape(x)}</w:t></w:r></w:p>' for x in lines)
    doc = f'<?xml version="1.0" encoding="UTF-8" standalone="yes"?><w:document {W}><w:body>{body}</w:body></w:document>'
    path.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(path, "w", zipfile.ZIP_DEFLATED) as z:
        for name, text in (("[Content_Types].xml", TYPES), ("_rels/.rels", RELS), ("word/document.xml", doc)):
            z.writestr(zipfile.ZipInfo(name, (2026, 1, 1, 0, 0, 0)), text)


rnd = random.Random(17)
SURNAMES = "Alderby Brantome Corvell Dunmarsh Eskelby Farrowell Gantrey Holmsted Ivenhall Jessamy Kelwick Lorimond Marchbank Netherby Ostrand".split()
rows, used = [], set()
while len(rows) < 60:
    n = rnd.randint(100000, 999999)
    if n in used:
        continue
    used.add(n)
    rows.append([f"BF-{n}-{rnd.choice('ACDEH')}", rnd.choice(SURNAMES),
                 f"{rnd.randint(1945, 2001)}-{rnd.randint(1, 12):02}-{rnd.randint(1, 28):02}", f"SITE{rnd.randint(1, 9):02}"])
with open(HERE / "patient-ids.csv", "w", newline="", encoding="ascii") as f:
    csv.writer(f, lineterminator="\r\n").writerows([["PatientID", "FamilyName", "DateOfBirth", "SiteCode"], *rows])

CONSENT = [
    "Brackenfold Pharma · Trial participant consent form", "Study title:", "Participant name:", "Participant number:",
    "I have read the participant information sheet for this study and I have had time to ask questions about it.",
    "I understand that taking part is voluntary, and that I can leave the study at any time without giving a reason.",
    "I understand that the study team will keep my samples in a locked freezer and will store my results under a number, not under my name.",
    "I agree that the study doctor may tell my own doctor that I am taking part in this study.",
    "I agree to take part in the study named at the top of this form.", "Signature of participant:", "Date:", "Signature of study doctor:",
]
fill = dict(zip(CONSENT, CONSENT))
fill.update({"Study title:": "Study title: BRK-204, Phase III", "Participant name:": f"Participant name: {rows[4][1]}",
             "Participant number:": f"Participant number: {rows[4][0]}", "Date:": "Date: 14 May 2026"})
out = HERE / "files"
docx(HERE / "consent-form-blank.docx", CONSENT)
docx(out / "Consent form - completed.docx", [fill[x] for x in CONSENT])
docx(out / "BRK-204 Phase III results.docx", [
    "BRK-204 Phase III results · not published", "Made-up data for a lab. No real medicine, trial or patient.",
    "The main result: 61 of 100 people improved on BRK-204, and 38 of 100 on the dummy pill.",
    "Two patients left the study because of side effects.", "Patient list, first ten:",
    *[f"Patient {r[0]}   {r[1]}   born {r[2]}   {r[3]}" for r in rows[:10]]])
# Right shape, wrong numbers: the custom type matches these, exact data match must not.
fake = [f"BF-{n}-C" for n in range(100001, 100011) if n not in used]
docx(out / "Training slides - example numbers.docx", ["How to read a patient number", "These numbers are examples. They belong to nobody.",
                                                       *[f"Patient {x}" for x in fake]])
docx(out / "Canteen menu.docx", ["This week in the canteen", "Monday: lentil soup. Tuesday: baked potatoes. Wednesday: fish pie."])

if "--seed" in sys.argv:
    dest = Path(sys.argv[sys.argv.index("--seed") + 1])
    acts = ["BRK-204", "BRK-310", "BRK-117", "BRK-552"]; fillers = ["lactose", "starch", "cellulose", "mannitol"]; coat = ["film", "sugar", "enteric"]
    for i in range(60):
        a, x, y = rnd.choice(acts), *rnd.sample(fillers, 2)
        docx(dest / "formulation" / f"formulation-{i:03}.docx", [
            f"Formulation record {i + 1}: {a} tablet", f"Active ingredient: {a}, {rnd.randint(5, 80)} mg per tablet.",
            f"Excipients: {x} {rnd.randint(50, 200)} mg, {y} {rnd.randint(10, 60)} mg, magnesium stearate {rnd.randint(1, 5)} mg.",
            f"Blend for {rnd.randint(8, 30)} minutes, then compress at {rnd.randint(8, 20)} kN. Finish with a {rnd.choice(coat)} coat.",
            f"Dissolution target: {rnd.randint(75, 90)} percent in {rnd.choice([30, 45, 60])} minutes. Batch size {rnd.randint(5, 80)} kg."])
    topics = [("Travel request", "Train to {c} on day {n}. Hotel for {m} nights. Manager approval needed."),
              ("Meeting notes", "We met in {c}. {n} people came. Next meeting in {m} weeks. Actions were shared out."),
              ("Supplier invoice", "Invoice {n} from the {c} office supplies shop. {m} boxes of paper. Pay in 30 days."),
              ("Job advert", "We are hiring in {c}. {m} days a week in the office. Apply before day {n}.")]
    for i in range(160):
        t, text = topics[i % 4]
        docx(dest / "other" / f"other-{i:03}.docx", [f"{t} {i + 1}", *[text.format(c=rnd.choice(["Leeds", "Cork", "Turin", "Malmo"]), n=rnd.randint(1, 900), m=rnd.randint(1, 9)) for _ in range(4)]])
print("samples written")
