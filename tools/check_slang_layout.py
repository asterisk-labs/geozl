#!/usr/bin/env python3

import json
import sys

# The buffers of each program in binding order.
SAMPLES = ["payload", "output", "outputBytes"]
LANES = [
    *SAMPLES,
    "symbols",
    "trees",
    "nodes",
    "pivcoBlocks",
    "lanes",
    "laneBytes",
    "scratch",
    "laneBlocks",
    "joins",
]
LAYOUTS = {
    "pfor": [*SAMPLES, "blocks"],
    "planar_zigzag_pfor": [
        *SAMPLES,
        "bandFrames",
        "strips",
        "bandBlocks",
        "status",
        "blockChunks",
        "chunkSizes",
    ],
    "lanes": LANES,
    "planar_zigzag_lanes": [*LANES, "planes"],
    "wavelet": [
        *SAMPLES,
        "words",
        "tiles",
        "strips",
        "matrices",
        "ownTaps",
        "maps",
        "refs",
        "refWeights",
        "holes",
        "jobs",
        "status",
        "tables",
        "stripStates",
        "levels",
        "contexts",
        "lows",
        "samples",
        "reduced",
        "sharedSamples",
        "samples4",
    ],
    "place": ["source", "copies", "target"],
}


def binding_index(binding: dict[str, object]) -> int:
    index = binding.get("index")
    if isinstance(index, int):
        return index
    offset = binding.get("offset")
    if (
        binding.get("kind") == "uniform"
        and binding.get("size") == 16
        and isinstance(offset, int)
        and offset % 16 == 0
    ):
        return offset // 16
    raise ValueError(f"unsupported resource binding: {binding}")


def main() -> int:
    if len(sys.argv) != 3 or sys.argv[2] not in LAYOUTS:
        print(f"usage: check_slang_layout.py reflection.json {'|'.join(LAYOUTS)}")
        return 2

    with open(sys.argv[1], encoding="utf-8") as file:
        reflection = json.load(file)
    # Push constants do not occupy descriptor bindings.
    actual = [
        (parameter["name"], binding_index(parameter["binding"]))
        for parameter in reflection["parameters"]
        if parameter["binding"].get("kind") != "pushConstantBuffer"
    ]
    expected = [
        (name, index) for index, name in enumerate(LAYOUTS[sys.argv[2]])
    ]
    if actual != expected:
        print(f"unexpected {sys.argv[2]} buffer layout: {actual}")
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
