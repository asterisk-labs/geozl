#!/usr/bin/env python3
"""Check SPIR-V capabilities against features turned on in runtime_vulkan.c.

Some drivers load modules with declared features that were not turned on,
so tests on those cards may pass. If this check fails, turn on the feature
in runtime_vulkan.c. Add a CAPABILITIES entry if the capability is new.
"""

import struct
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
RUNTIME = ROOT / "core" / "src" / "runtime" / "runtime_vulkan.c"

MAGIC = 0x07230203
HEADER_WORDS = 5
# An OpCapability is this word and then the number of the capability.
OP_CAPABILITY = 2 << 16 | 17

# Map each SPIR-V capability to its name and the runtime text that turns it on.
CAPABILITIES = {
    1: ("Shader", ""),
    11: ("Int64", "shaderInt64 = VK_TRUE"),
    22: ("Int16", "shaderInt16 = VK_TRUE"),
    39: ("Int8", "shaderInt8 = VK_TRUE"),
    61: ("GroupNonUniform", "VK_SUBGROUP_FEATURE_BASIC_BIT"),
    62: ("GroupNonUniformVote", "VK_SUBGROUP_FEATURE_VOTE_BIT"),
    63: ("GroupNonUniformArithmetic", "VK_SUBGROUP_FEATURE_ARITHMETIC_BIT"),
    64: ("GroupNonUniformBallot", "VK_SUBGROUP_FEATURE_BALLOT_BIT"),
    65: ("GroupNonUniformShuffle", "VK_SUBGROUP_FEATURE_SHUFFLE_BIT"),
    4433: ("StorageBuffer16BitAccess", "storageBuffer16BitAccess = VK_TRUE"),
    4434: ("UniformAndStorageBuffer16BitAccess",
           "uniformAndStorageBuffer16BitAccess = VK_TRUE"),
    4448: ("StorageBuffer8BitAccess", "storageBuffer8BitAccess = VK_TRUE"),
    4449: ("UniformAndStorageBuffer8BitAccess",
           "uniformAndStorageBuffer8BitAccess = VK_TRUE"),
}


def capabilities(module):
    data = module.read_bytes()
    words = struct.unpack(f"<{len(data) // 4}I", data)
    if words[0] != MAGIC:
        sys.exit(f"{module.name} is not a SPIR-V module")
    declared = []
    at = HEADER_WORDS
    # SPIR-V puts every OpCapability first.
    while words[at] == OP_CAPABILITY:
        declared.append(words[at + 1])
        at += 2
    return declared


def main():
    runtime = RUNTIME.read_text()
    missing = 0
    for module in map(Path, sys.argv[1:]):
        for number in capabilities(module):
            name, needs = CAPABILITIES.get(number, (f"{number}", None))
            if needs is None or needs not in runtime:
                print(f"{module.name} declares SPIR-V capability {name}, "
                      "which runtime_vulkan.c does not turn on")
                missing += 1
    return 1 if missing else 0


if __name__ == "__main__":
    sys.exit(main())
