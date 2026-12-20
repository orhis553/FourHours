"""Rebuild one offline HTML file using the checked native and study outputs."""
import argparse
import csv
import json
from pathlib import Path


def numeric(text):
    try:
        return float(text)
    except ValueError:
        return text


def read(file):
    with file.open(encoding="utf-8") as f:
        return [{k: numeric(v) for k, v in row.items()} for row in csv.DictReader(f)]


def generate(root):
    demo, src = root/"demo", root/"results"
    data = {k:read(src/"native"/(k+".csv")) for k in ("dusk", "price_only", "community")}
    for k in ("frontier", "paired_intervals", "feeder", "by_clock"):
        data[k] = read(src/(k+".csv"))
    assert len(data["dusk"]) == 96 and len(data["community"]) == 288
    assert len(data["frontier"]) == 15 and len(data["feeder"]) == 12
    raw = json.dumps(data, ensure_ascii=True, allow_nan=False, separators=(",", ":")).replace("<","\\u003c")
    page = (demo/"template.html").read_text(encoding="utf-8")
    for tag, name in [("STYLE","lab.css"), ("ENGINE","engine.js"), ("VIEWS","views.js")]:
        page = page.replace("{{"+tag+"}}", (demo/name).read_text(encoding="utf-8"))
    page = page.replace("{{DATA}}", raw)
    assert "{{DATA}}" not in page
    target = demo/"replay.html"
    tmp = target.with_suffix(".tmp")
    tmp.write_text(page, encoding="utf-8")
    tmp.replace(target)
    print(f"Embedded {len(raw):,} bytes of evidence in {target.name}")


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[1])
    generate(ap.parse_args().root)
