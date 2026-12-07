"""Copy the native sources the R package compiles into bindings/r/src/ext.

R builds a package from its own directory, so the GeoZL core and the OpenZL
pieces its CMake reaches are carried inside it. The R build configures them
with the same CMake files as every other build.
"""

import re
import shutil
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PACKAGE = ROOT / "bindings" / "r"
# Short, so OpenZL's deepest file stays within tar's portable 100 bytes.
VENDOR = PACKAGE / "src" / "ext"
OPENZL = ROOT / "extern" / "openzl"


def r_package_version(version: str) -> str:
    """Map a SemVer prerelease to an R version below its final release."""
    base, separator, prerelease = version.partition("-")
    if not separator:
        return base
    match = re.fullmatch(r"(alpha|beta|rc)\.(\d+)", prerelease)
    if match is None:
        raise SystemExit(f"cannot map prerelease {version!r} to an R version")
    major, minor, patch = map(int, base.split("."))
    if patch:
        patch -= 1
    elif minor:
        minor -= 1
    elif major:
        major -= 1
    else:
        raise SystemExit(f"cannot map prerelease {version!r} to an R version")
    phase = {"alpha": 0, "beta": 100, "rc": 200}[match.group(1)]
    build = 9000 + phase + int(match.group(2))
    return f"{major}.{minor}.{patch}.{build}"


def copy(source: Path, destination: Path, *skip: str) -> None:
    destination.parent.mkdir(parents=True, exist_ok=True)
    if source.is_dir():
        # Dotfiles such as .clang-format are not sources, and R flags them;
        # the generator scripts in Python are not needed to build.
        shutil.copytree(source, destination, dirs_exist_ok=True,
                        ignore=shutil.ignore_patterns(".*", "*.py", *skip))
    else:
        shutil.copy2(source, destination)


def main() -> None:
    if not (OPENZL / "deps" / "zstd" / "lib" / "zstd.h").exists():
        raise SystemExit("extern/openzl and its deps are missing, run make submodules")
    shutil.rmtree(VENDOR, ignore_errors=True)

    copy(ROOT / "core" / "CMakeLists.txt", VENDOR / "core" / "CMakeLists.txt")
    copy(ROOT / "VERSION", VENDOR / "VERSION")
    copy(ROOT / "core" / "include", VENDOR / "core" / "include")
    # The R package builds without the GPU runtime but still needs its stub.
    copy(ROOT / "core" / "src", VENDOR / "core" / "src", "gpu")
    copy(ROOT / "core" / "src" / "gpu" / "unavailable.c",
         VENDOR / "core" / "src" / "gpu" / "unavailable.c")

    # build-scripts/make holds GNU Makefiles, which R flags; CMake reads only cmake/.
    for part in ("CMakeLists.txt", "LICENSE", "build-scripts/cmake", "include", "src"):
        copy(OPENZL / part, VENDOR / "openzl" / part)
    # tools/ is always added. Its subdirectories build nothing with the tools
    # off, except fileio, whose library is declared unconditionally.
    copy(OPENZL / "tools" / "CMakeLists.txt",
         VENDOR / "openzl" / "tools" / "CMakeLists.txt")
    for listfile in (OPENZL / "tools").glob("*/CMakeLists.txt"):
        copy(listfile, VENDOR / "openzl" / listfile.relative_to(OPENZL))
    copy(OPENZL / "tools" / "fileio", VENDOR / "openzl" / "tools" / "fileio")
    # The top level always declares the profile graph library too.
    for name in ("profile_graphs.cpp", "profile_graphs.h"):
        copy(OPENZL / "cli" / "utils" / name,
             VENDOR / "openzl" / "cli" / "utils" / name)
    for dep in ("zstd", "lz4"):
        # lz4's CMake reads its README for CPack.
        for part in ("lib", "build/cmake", "LICENSE", "COPYING", "README.md"):
            if (OPENZL / "deps" / dep / part).exists():
                # Their own GNU Makefiles go unused, and R flags them.
                copy(OPENZL / "deps" / dep / part,
                     VENDOR / "openzl" / "deps" / dep / part, "Makefile", "dll")

    # Binding package versions follow VERSION, like the wheel's.
    version = (ROOT / "VERSION").read_text().strip()
    versions = (
        (PACKAGE / "DESCRIPTION", r"(?m)^Version: .*$",
         f"Version: {r_package_version(version)}"),
        (ROOT / "bindings" / "julia" / "Project.toml",
         r'(?m)^version = ".*"$', f'version = "{version}"'),
        (ROOT / "bindings" / "rust" / "Cargo.toml",
         r'(?m)^version = ".*"$', f'version = "{version}"'),
        (ROOT / "bindings" / "rust" / "Cargo.toml",
         r'(?m)^(geozl-sys = .*version = "=)[^"]*"', rf'\g<1>{version}"'),
        (ROOT / "tools" / "wasm" / "js" / "package.json",
         r'(?m)^  "version": ".*",$', f'  "version": "{version}",'),
    )
    for path, pattern, replacement in versions:
        text = path.read_text()
        updated, count = re.subn(pattern, replacement, text)
        if count != 1:
            raise SystemExit(f"cannot find the version in {path}")
        if updated != text:
            path.write_text(updated)

    licenses = PACKAGE / "inst" / "licenses"
    shutil.rmtree(licenses, ignore_errors=True)
    for name in ("LICENSE.OpenZL", "LICENSE.xxHash", "LICENSE.pdqsort",
                 "LICENSE.Zstandard", "LICENSE.divsufsort",
                 "LICENSE.JoinPaths", "LICENSE.LZ4"):
        copy(ROOT / "licenses" / name, licenses / name)
    # The R source package also carries LZ4's non-lib CMake and README files.
    copy(OPENZL / "deps" / "lz4" / "programs" / "COPYING",
         licenses / "COPYING.LZ4")


if __name__ == "__main__":
    main()
