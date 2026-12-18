#!/usr/bin/env python3
"""Check core/src/gpu/vulkan_api.h against the Vulkan headers.

The runtime declares the part of Vulkan it uses by hand. This builds one
program from that header and one from <vulkan/vulkan.h>, each printing the
size and field offsets of every struct and the value of every enum constant,
VK_TRUE and VK_WHOLE_SIZE, and fails on any difference. Function signatures
are not checked. CC and CFLAGS choose the compiler and where the
headers are.
"""

import os
import re
import shlex
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
HEADER = ROOT / "core" / "src" / "gpu" / "vulkan_api.h"

STRUCT = re.compile(r"typedef struct \{\n(.*?)\n\} (Vk\w+);", re.S)
FIELD = re.compile(r"(\w+)(?:\[[^\]]+\])?;$")
CONSTANT = re.compile(r"^  (VK_\w+) =", re.M)
# Object-like macros that vulkan_core.h also defines.
MACRO = re.compile(r"^#define (VK_TRUE|VK_WHOLE_SIZE) ", re.M)


def expressions(text):
    lines = []
    for body, name in STRUCT.findall(text):
        lines.append((f"sizeof {name}", f"sizeof({name})"))
        for line in body.splitlines():
            match = FIELD.search(line.strip())
            if match is None:
                sys.exit(f"cannot read a field of {name}: {line.strip()}")
            field = match.group(1)
            lines.append((f"{name}.{field}", f"offsetof({name}, {field})"))
    for name in CONSTANT.findall(text) + MACRO.findall(text):
        lines.append((name, f"(long long)({name})"))
    if not lines:
        sys.exit(f"no declarations found in {HEADER}")
    return lines


def program(include, lines):
    body = "\n".join(
        f'  printf("%s %lld\\n", "{label}", (long long){value});'
        for label, value in lines
    )
    return (
        f"{include}\n#include <stddef.h>\n#include <stdio.h>\n\n"
        f"int main(void) {{\n{body}\n  return 0;\n}}\n"
    )


def run(directory, name, source):
    path = Path(directory) / f"{name}.c"
    binary = Path(directory) / name
    path.write_text(source)
    compiler = shlex.split(os.environ.get("CC", "cc"))
    flags = shlex.split(os.environ.get("CFLAGS", ""))
    subprocess.run(
        [*compiler, *flags, "-std=c11", f"-I{ROOT / 'core' / 'src'}", str(path),
         "-o", str(binary)],
        check=True,
    )
    output = subprocess.run([str(binary)], check=True, capture_output=True,
                            text=True).stdout
    return dict(line.rsplit(" ", 1) for line in output.splitlines())


def main():
    lines = expressions(HEADER.read_text())
    with tempfile.TemporaryDirectory() as directory:
        ours = run(directory, "ours", program('#include "gpu/vulkan_api.h"',
                                              lines))
        theirs = run(directory, "theirs",
                     program("#include <vulkan/vulkan.h>", lines))
    differences = [label for label, _ in lines if ours[label] != theirs[label]]
    for label in differences:
        print(f"{label}: {ours[label]} here, {theirs[label]} in vulkan.h")
    if differences:
        return 1
    print(f"vulkan_api.h matches vulkan.h in {len(lines)} checks")
    return 0


if __name__ == "__main__":
    sys.exit(main())
