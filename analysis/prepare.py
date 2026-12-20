"""Validate the original Ausgrid archive, cache time × home energy and flag estimates."""
from __future__ import annotations
import argparse
import csv
import hashlib
import io
import json
import urllib.request
import zipfile
from collections import Counter
from datetime import date, timedelta
from pathlib import Path

import numpy as np

URL = "https://pierreh.eu/downloads/Ausgrid_solar_home_data.zip"
EXPECTED = "5a766f52b6c8b3b72730380f4422e478934bc94640a4b089dd0e0e3c055c5d82"
N_HOMES = 300
CHANNELS = ("GC", "GG", "CL")
YEARS = (2010, 2011, 2012)


def get_archive(path):
    if not path.exists():
        path.parent.mkdir(parents=True, exist_ok=True)
        tmp = path.with_suffix(".part")
        with urllib.request.urlopen(URL, timeout=180) as response, tmp.open("wb") as stream:
            for chunk in iter(lambda: response.read(1024**2), b""):
                stream.write(chunk)
        if hashlib.sha256(tmp.read_bytes()).hexdigest() != EXPECTED:
            raise ValueError("Downloaded archive differs from the archived study copy")
        tmp.replace(path)
    if hashlib.sha256(path.read_bytes()).hexdigest() != EXPECTED:
        raise ValueError("Input digest differs from the documented Ausgrid copy")
    return path


def parse_year(z, year):
    first, end = date(year, 7, 1), date(year+1, 7, 1)
    days = (end - first).days
    channels = np.full((3, days, 48, N_HOMES), np.nan, np.float32)
    seen = np.zeros((3, days, N_HOMES), bool)
    bad = np.zeros_like(seen)
    categories = Counter()
    dates = {}
    for t in range(days):
        d = first + timedelta(days=t)
        month = "Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec".split()[d.month-1]
        dates[f"{d.day}-{month}-{d.year%100:02d}"] = t
        dates[f"{d.day}/{d.month:02d}/{d.year}"] = t
    name = f"Solar home {year}-{year+1}.csv"
    with z.open(name) as f:
        reader = csv.reader(io.TextIOWrapper(f, encoding="cp1252", newline=""))
        next(reader)
        header = next(reader)
        assert len(header) == (53 if year == 2010 else 54) and header[5] == "0:30" and header[52] == "0:00", header
        for row in reader:
            if not row or not row[0].strip():
                continue
            if len(row) != len(header):
                raise ValueError((reader.line_num, len(row)))
            h = int(row[0]) - 1
            if h not in range(N_HOMES):
                raise ValueError("Unknown household")
            c = CHANNELS.index(row[3].strip())
            day = dates[row[4]]
            if seen[c, day, h]:
                raise ValueError(f"Duplicate {year} row {reader.line_num}")
            seen[c, day, h] = True
            quality = row[53].strip() if year != 2010 else ""
            categories[(CHANNELS[c], quality)] += 1
            bad[c, day, h] = quality != ""
            channels[c, day, :, h] = row[5:53]
    primary_gaps = ~seen[:2].all(axis=0)
    bad[:2] |= ~seen[:2]
    # Preserve primary gaps as NaN. The analysis uses complete homes, never zero energy.
    if not np.isfinite(channels[:2].transpose(0, 1, 3, 2)[seen[:2]]).all():
        raise ValueError("Nonfinite meter increment in a supplied row")
    # A missing CL channel means no separately metered controlled-load service.
    no_cl = ~seen[2].any(axis=0)
    incomplete = (~seen[2][:, ~no_cl]).sum()
    # A few services appear/disappear during a year. CL never enters the controller.
    # Zero-fill missing CL rows only for the supplier's all-channel audit.
    bad[2] |= (~seen[2]) & (~no_cl[None, :])
    channels[2] = np.where(seen[2, :, None, :], channels[2], 0.0)
    if not np.isfinite(channels[2]).all() or np.nanmin(channels) < 0:
        raise ValueError("Nonfinite or negative meter increment")
    totals = np.nansum(channels, axis=(1, 2), dtype=float)
    summary = dict(first_day=str(first), days=days, households=N_HOMES,
                   half_hours=days*48, missing_primary_rows=int((~seen[:2]).sum()),
                   homes_with_missing_primary=(np.flatnonzero(primary_gaps.any(axis=0))+1).tolist(),
                   nonactual_home_days=int(bad.any(axis=0).sum()),
                   nonactual_main_days=int(bad[:2].any(axis=0).sum()),
                   all_actual_main_homes=int((~bad[:2].any(axis=(0, 1))).sum()),
                   homes_with_cl=int((~no_cl).sum()), partial_cl_missing_days=int(incomplete),
                   counts={f"{c}_{q or 'actual'}": n for (c, q), n in sorted(categories.items())},
                   mean_use_kwh=float((totals[0]+totals[2]).mean()),
                   mean_pv_kwh=float(totals[1].mean()),
                   load_kwh=float(totals[0].sum()), pv_kwh=float(totals[1].sum()))
    out = {c: np.ascontiguousarray(channels[i].reshape(-1, N_HOMES))
           for i, c in enumerate(CHANNELS)}
    out["available"] = ~primary_gaps
    out["actual"] = ~bad[:2].any(axis=0)
    out["all_actual"] = ~bad.any(axis=0)
    return out, summary


def prepare(archive, cache):
    cache.mkdir(exist_ok=True, parents=True)
    audit = {"archive_sha256": EXPECTED, "url": URL, "years": []}
    with zipfile.ZipFile(get_archive(archive)) as z:
        for start in YEARS:
            arrays, meta = parse_year(z, start)
            print(json.dumps(meta), flush=True)
            np.savez(cache / f"meters_{start}.npz", **arrays)
            audit["years"].append(meta)
    (cache / "meters.json").write_text(json.dumps(audit, indent=2)+"\n", encoding="utf-8")


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--archive", type=Path, default=Path("cache/ausgrid.zip"))
    ap.add_argument("--cache", type=Path, default=Path("cache"))
    opts = ap.parse_args()
    prepare(opts.archive, opts.cache)
