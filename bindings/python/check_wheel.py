"""Check licence notices and native libraries in a wheel.

    python bindings/python/check_wheel.py dist/*.whl
"""

import sys
import zipfile
from pathlib import Path

NOTICES = ("LICENSE", "NOTICE", "LICENSE.OpenZL", "LICENSE.xxHash",
           "LICENSE.pdqsort", "LICENSE.Zstandard", "LICENSE.LZ4")

LIB_SUFFIXES = (".so", ".dylib", ".dll")

# Match gpu_unavailable.c to reject wheels built without GPU support.
NO_GPU = b"GPU support is not built in"


def check(path: Path) -> list[str]:
    with zipfile.ZipFile(path) as wheel:
        names = set(wheel.namelist())
        libs = {n: wheel.read(n) for n in sorted(names)
                if n.startswith("geozl/_lib/") and n.endswith(LIB_SUFFIXES)}
    bad = []

    dist_info = {n.split("/")[0] for n in names if n.endswith(".dist-info/METADATA")}
    if len(dist_info) != 1:
        return [f"expected one dist-info, found {sorted(dist_info)}"]
    info = dist_info.pop()

    for notice in NOTICES:
        want = f"{info}/licenses/{notice}"
        if want not in names:
            bad.append(f"missing {want}")

    if not libs:
        bad.append("no native library under geozl/_lib/")
    bad += [f"{name} was built without GPU support"
            for name, library in libs.items() if NO_GPU in library]

    return bad


def main(argv: list[str]) -> int:
    if len(argv) < 2:
        print(__doc__, file=sys.stderr)
        return 2

    failed = False
    for arg in argv[1:]:
        path = Path(arg)
        bad = check(path)
        for line in bad:
            print(f"{path.name}: {line}", file=sys.stderr)
        if bad:
            failed = True
        else:
            print(f"{path.name}: notices and native library present")
    return 1 if failed else 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
