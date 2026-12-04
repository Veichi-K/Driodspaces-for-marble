#!/usr/bin/env python3
"""Compare all baseline export keys in two Module.symvers files (host-side only)."""
import argparse
import pathlib
import sys


def read_symvers(path):
    rows = {}
    for lineno, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        if not line.strip():
            continue
        fields = line.split()
        if len(fields) not in (4, 5):
            raise ValueError(f"{path}:{lineno}: unexpected format")
        crc, symbol, module, export_type, *namespace = fields
        key = (symbol, module)
        if key in rows:
            raise ValueError(f"{path}:{lineno}: duplicate export {key}")
        rows[key] = (int(crc, 16), export_type, *(namespace or [""]))
    if not rows:
        raise ValueError(f"{path}: no exports")
    return rows


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("baseline", type=pathlib.Path)
    parser.add_argument("candidate", type=pathlib.Path)
    args = parser.parse_args()
    try:
        old, new = read_symvers(args.baseline), read_symvers(args.candidate)
    except (OSError, ValueError) as error:
        print(error, file=sys.stderr)
        return 2
    missing = sorted(old.keys() - new.keys())
    added = sorted(new.keys() - old.keys())
    changed = sorted(key for key in old.keys() & new.keys() if old[key] != new[key])
    for label, keys in (("missing", missing), ("changed", changed), ("added", added)):
        print(f"{label}: {len(keys)}")
        for symbol, module in keys[:25]:
            print(f"  {symbol} [{module}]")
    print("This checks exports only, not structure layout, vendor modules, signing, or boot.")
    return int(bool(missing or changed))


if __name__ == "__main__":
    sys.exit(main())
