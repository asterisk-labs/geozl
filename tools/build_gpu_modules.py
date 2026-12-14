#!/usr/bin/env python3
"""Compile the Slang GPU programs into the modules core/modules embeds.

Metal source builds anywhere slangc runs. PTX needs slangc's NVRTC, and the
driver only loads PTX from an NVRTC no newer than itself, so build it with the
oldest CUDA the library should support. HIP source is Slang's CUDA output
with its prelude replaced by core/src/runtime/slang/hip_prelude.h. Vulkan SPIR-V keeps
each entry point's name so the runtime can find its kernels.

Each build records the compiler inputs and every generated module in
OUTDIR/sources.sha256. --check fails when an input or output is stale, or when
a Vulkan module declares a feature the runtime does not turn on.
"""

import hashlib
import inspect
import json
import pathlib
import re
import subprocess
import sys
import tempfile

SLANG_VERSION = "2026.19"
ROOT = pathlib.Path(__file__).resolve().parent.parent
SOURCES = ROOT / "core" / "src"
SHARED = SOURCES / "runtime" / "slang"
MODULE_DIR = ROOT / "core" / "modules"
MANIFEST = "sources.sha256"
TARGETS = ("metal", "ptx", "hip", "spv")
SLANG_TARGETS = {"metal": "metal", "ptx": "ptx", "hip": "cuda", "spv": "spirv"}
TARGET_FLAGS = {"spv": ("-fvk-use-entrypoint-name", "-D", "VK_GROUP_BASE")}
HIP_PRELUDE = SHARED / "hip_prelude.h"
# What only one program needs. With WIDE the kernels of wavelet multiply in 64
# bits, and without it they split such a product in two. Vulkan drivers leave
# SPIR-V much as it comes, so slangc has to optimize a long kernel.
PROGRAM_FLAGS = {
    ("wavelet", "ptx"): ("-D", "WIDE"),
    ("wavelet", "hip"): ("-D", "WIDE"),
    ("wavelet", "spv"): ("-O3",),
}
# A program can bring HIP functions that the prelude does not have.
HIP_HEADERS = {"wavelet": SOURCES / "codecs/wavelet/gpu/wavelet_hip.h"}
FIXED_FLAGS = ("-line-directive-mode", "none")
CHECK = ROOT / "tools" / "check_slang_layout.py"
FEATURES = ROOT / "tools" / "check_vulkan_features.py"
LANES = ["decode_symbols", "unpack_lane_blocks", "join_lanes"]
# Each program, its entry points and the element widths it is built for.
MODULES = {
    "pfor": ("codecs/pfor/gpu/pfor.slang", ["unpack_blocks"], [1, 2]),
    "planar_zigzag_pfor": (
        "codecs/planar_zigzag_pfor/gpu/planar_zigzag_pfor.slang",
        ["size_chunks", "plan_blocks", "decode_strips"],
        [1, 2],
    ),
    "lanes": ("codecs/lanes/gpu/lanes.slang", LANES, [1, 2, 4]),
    "planar_zigzag_lanes": (
        "codecs/planar_zigzag_lanes/gpu/planar_zigzag_lanes.slang",
        [*LANES, "scan_planes", "scan_rows", "scan_columns"],
        [1, 2, 4],
    ),
    "wavelet": (
        "codecs/wavelet/gpu/wavelet.slang",
        ["unpack", "dequantize", "synth_coarse", "synth_2", "synth_1",
         "synth_0", "filter_own", "reduce", "mix", "align_cols", "align_rows",
         "store"],
        [2],
    ),
    "place": ("runtime/slang/place.slang", ["place"], [1, 2, 4, 8, 16]),
}


def flags_of(name: str, target: str) -> tuple[str, ...]:
    return TARGET_FLAGS.get(target, ()) + PROGRAM_FLAGS.get((name, target), ())


def module_names(target: str) -> list[str]:
    return [f"{name}{width}.{target}"
            for name, (_, _, widths) in MODULES.items() for width in widths]


def file_digest(path: pathlib.Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def sources_digest(target: str) -> str:
    digest = hashlib.sha256(SLANG_VERSION.encode())
    digest.update(target.encode())
    digest.update(json.dumps(MODULES, sort_keys=True).encode())
    digest.update(json.dumps(FIXED_FLAGS).encode())
    digest.update(json.dumps([flags_of(name, target) for name in MODULES]).encode())
    for path in sorted(SOURCES.rglob("*.slang")):
        data = path.read_bytes()
        name = path.relative_to(ROOT).as_posix()
        digest.update(f"{name}\0{len(data)}\0".encode() + data)
    if target == "hip":
        digest.update(HIP_PRELUDE.read_bytes())
        for name, header in sorted(HIP_HEADERS.items()):
            digest.update(name.encode() + header.read_bytes())
        for function in (hip_source, add_hip_header):
            digest.update(inspect.getsource(function).encode())
    return digest.hexdigest()


def hip_source(cuda: str) -> str:
    # slangc either includes its prelude by path or pastes it in.
    kernels, included = re.subn(r'^#include ".*slang-cuda-prelude\.h"\n', "",
                                cuda, count=1, flags=re.M)
    if not included:
        ends = list(re.finditer(r"^#endif.*\n", cuda, re.M))
        kernels = cuda[ends[-1].end():] if ends else ""
    kernels, defined = re.subn(
        r'^extern "C" (__constant__ \w+ SLANG_globalParams;)$',
        r'extern "C" { \1 }', kernels, flags=re.M)
    if defined != 1 or re.search(r"^#\s*(if|include)", kernels, re.M):
        raise SystemExit("unexpected Slang CUDA output")
    return HIP_PRELUDE.read_text() + kernels


def add_hip_header(source: str, header: pathlib.Path) -> str:
    prelude = HIP_PRELUDE.read_text()
    return prelude + header.read_text() + source.removeprefix(prelude)


def read_manifest(out: pathlib.Path) -> dict[str, str]:
    try:
        lines = (out / MANIFEST).read_text().splitlines()
    except FileNotFoundError:
        return {}
    return {target: digest for target, _, digest in
            (line.partition(" ") for line in lines)}


def check() -> int:
    recorded = read_manifest(MODULE_DIR)
    stale = []
    for target in TARGETS:
        if recorded.get(f"{target}:sources") != sources_digest(target):
            stale.append(target)
            continue
        for name in module_names(target):
            path = MODULE_DIR / name
            try:
                digest = file_digest(path)
            except FileNotFoundError:
                stale.append(target)
                break
            if recorded.get(f"{target}:{name}") != digest:
                stale.append(target)
                break
    if stale:
        print(f"stale {' and '.join(stale)} modules, rebuild them with "
              "tools/build_gpu_modules.py")
        return 1
    modules = [str(MODULE_DIR / name) for name in module_names("spv")]
    if subprocess.run([sys.executable, str(FEATURES), *modules]).returncode:
        return 1
    print("GPU modules are up to date")
    return 0


def main() -> int:
    if sys.argv[1:] == ["--check"]:
        return check()
    if len(sys.argv) != 4 or sys.argv[2] not in TARGETS:
        print("usage: build_gpu_modules.py SLANGC metal|ptx|hip|spv OUTDIR | "
              "--check")
        return 2
    slangc, target, out = sys.argv[1], sys.argv[2], pathlib.Path(sys.argv[3])
    version = subprocess.run([slangc, "-version"], capture_output=True,
                             text=True, check=True)
    if (version.stdout + version.stderr).split()[0] != SLANG_VERSION:
        print(f"Slang {SLANG_VERSION} is required")
        return 1
    out.mkdir(parents=True, exist_ok=True)
    hip = target == "hip"
    with tempfile.TemporaryDirectory() as scratch:
        for name, (program, entries, widths) in MODULES.items():
            for width in widths:
                module = out / f"{name}{width}.{target}"
                reflection = pathlib.Path(scratch) / f"{module.name}.json"
                emitted = pathlib.Path(scratch) / f"{module.name}.cu"
                command = [slangc, str(SOURCES / program)]
                for entry in entries:
                    command += ["-entry", entry, "-stage", "compute"]
                command += ["-target", SLANG_TARGETS[target],
                            *flags_of(name, target),
                            "-D", f"ELT_BYTES={width}", *FIXED_FLAGS,
                            "-reflection-json", str(reflection),
                            "-o", str(emitted if hip else module)]
                subprocess.run(command, check=True)
                if hip:
                    source = hip_source(emitted.read_text())
                    if name in HIP_HEADERS:
                        source = add_hip_header(source, HIP_HEADERS[name])
                    module.write_text(source)
                subprocess.run([sys.executable, str(CHECK), str(reflection),
                                name], check=True)
                if target == "spv":
                    subprocess.run([sys.executable, str(FEATURES), str(module)],
                                   check=True)
    recorded = read_manifest(out)
    for key in [key for key in recorded if key.startswith(f"{target}:")]:
        del recorded[key]
    recorded[f"{target}:sources"] = sources_digest(target)
    for name in module_names(target):
        recorded[f"{target}:{name}"] = file_digest(out / name)
    (out / MANIFEST).write_text(
        "".join(f"{key} {recorded[key]}\n" for key in sorted(recorded)))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
