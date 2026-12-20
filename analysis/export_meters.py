"""Write analytical matrices in fixed order. No personally identifying columns."""
import argparse
from pathlib import Path
import numpy as np
from scipy.io import savemat
from prepare import YEARS


def export(cache):
    meta = [np.load(cache / f"meters_{year}.npz") for year in YEARS]
    clean = np.logical_and.reduce([y["actual"].all(axis=0) for y in meta])
    complete = np.logical_and.reduce([y["available"].all(axis=0) for y in meta])
    assert clean.sum() == 264 and complete.sum() == 299 and np.all(~clean | complete)
    ids = np.flatnonzero(complete)
    for year, y in zip(YEARS, meta):
        g = y["GC"][:, ids]
        p = y["GG"][:, ids]
        valid = y["actual"][:, ids]
        assert np.isfinite(g).all() and np.isfinite(p).all()
        # Source resolution is 1 Wh. Recover those decimals before fitting.
        scale = lambda x: np.rint(x.astype(float) * 1000) / 1000
        assert max(np.abs(scale(x)-x).max() for x in (g, p)) < 5e-6
        savemat(cache / f"year_{year}.mat", {
            "loadAC": scale(g), "pvAC": scale(p), "home": ids.astype(float) + 1,
            "isClean": clean[ids], "isActual": valid, "year": float(year)},
            do_compression=True, oned_as="row")
        print(f"{year}: {g.shape}, primary {clean.sum()}, complete {len(ids)}", flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cache", type=Path, default=Path("cache"))
    export(parser.parse_args().cache)
