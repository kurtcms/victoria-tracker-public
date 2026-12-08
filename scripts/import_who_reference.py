"""Import age-in-days LMS parameters from official WHO expanded growth tables."""
import argparse
import csv
import hashlib
import io
import json
from pathlib import Path
import urllib.request
import xml.etree.ElementTree as ET
import zipfile


OUTPUT = Path(__file__).resolve().parents[1] / "ios/VictoriaTracker/Resources/Growth"
BASE = "https://cdn.who.int/media/docs/default-source/child-growth/child-growth-standards/indicators/"
NAMESPACE = {"m": "http://schemas.openxmlformats.org/spreadsheetml/2006/main"}
HEADER = ["Day", "L", "M", "S"]


def lms_rows(workbook):
    with zipfile.ZipFile(io.BytesIO(workbook)) as archive:
        shared = ET.fromstring(archive.read("xl/sharedStrings.xml"))
        strings = ["".join(cell.itertext()) for cell in shared.findall("m:si", NAMESPACE)]
        sheet = ET.fromstring(archive.read("xl/worksheets/sheet1.xml"))

    rows = []
    for row in sheet.findall(".//m:row", NAMESPACE):
        values = []
        for cell in row.findall("m:c", NAMESPACE)[:4]:
            value = cell.findtext("m:v", namespaces=NAMESPACE)
            values.append(strings[int(value)] if cell.get("t") == "s" else value)
        rows.append(values)
    header = rows.index(HEADER)
    selected = [row for row in rows[header + 1:] if row and row[0] and row[0].isdigit()]
    if [int(row[0]) for row in selected] != list(range(1857)) or any(
        len(row) != 4 or any(value is None for value in row) for row in selected
    ):
        raise ValueError("Expected WHO LMS rows for days 0–1856")
    return selected


def download(url):
    request = urllib.request.Request(url, headers={
        "User-Agent": "Mozilla/5.0", "Referer": "https://www.who.int/",
    })
    with urllib.request.urlopen(request, timeout=30) as response:
        return response.read()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--height-workbooks", nargs=2, type=Path, metavar=("GIRLS", "BOYS"),
                        help="Import previously downloaded height workbooks only.")
    args = parser.parse_args()
    OUTPUT.mkdir(exist_ok=True)
    source = OUTPUT / "SOURCE.json"
    manifest = []
    if args.height_workbooks:
        manifest = [
            entry for entry in json.loads(source.read_text()) if "weight-for-age" in entry["reference"]
        ]

    for index, (sex, label, weight_version) in enumerate([
        ("female", "girls", "f01bc813_10"), ("male", "boys", "65cce121_10"),
    ]):
        if not args.height_workbooks:
            weight_url = (BASE + f"weight-for-age/expanded-tables/wfa-{label}-zscore-"
                          f"expanded-tables.xlsx?sfvrsn={weight_version}")
            manifest.append(write_table("weight", "weight-for-age", sex, weight_url, download(weight_url)))
        height_url = (BASE + "length-height-for-age/expandable-tables/"
                      f"lhfa-{label}-zscore-expanded-tables.xlsx")
        height_workbook = (args.height_workbooks[index].read_bytes() if args.height_workbooks
                           else download(height_url))
        manifest.append(write_table("height", "length/height-for-age", sex, height_url, height_workbook))

    manifest.sort(key=lambda entry: ("weight-for-age" not in entry["reference"], entry["sex"]))
    source.write_text(json.dumps(manifest, indent=2) + "\n")


def write_table(metric, indicator, sex, url, workbook):
    rows = lms_rows(workbook)
    destination = OUTPUT / f"who-{metric}-{sex}.csv"
    with destination.open("w", newline="") as output:
        writer = csv.writer(output, lineterminator="\n")
        writer.writerow(["day", "L", "M", "S"])
        writer.writerows(rows)
    print("Imported WHO reference:", indicator, sex)
    return {
        "reference": f"WHO Child Growth Standards (2006), expanded {indicator} z-score tables",
        "sex": sex, "source_url": url, "source_sha256": hashlib.sha256(workbook).hexdigest(),
        "csv_sha256": hashlib.sha256(destination.read_bytes()).hexdigest(), "rows": len(rows),
    }


if __name__ == "__main__":
    main()
