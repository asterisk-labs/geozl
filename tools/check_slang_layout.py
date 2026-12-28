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
# WebGPU allows fewer buffers, so a program with more keeps several arrays in
# one. It names the binding of each here.
WEBGPU_LAYOUTS = {
    "wavelet": {
        "payload": 0,
        "output": 1,
        "outputBytes": 2,
        "tiles": 4,
        "arrays": 8,
        "jobs": 12,
        "status": 13,
        "tables": 14,
        "stripStates": 15,
        "levels": 16,
        "contexts": 17,
        "lows": 18,
        "samples": 19,
        "reduced": 20,
        "samples4": 22,
        "firstJobs": 12,
    },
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
    webgpu = sys.argv[3:] == ["wgsl"]
    if len(sys.argv) != 3 + webgpu or sys.argv[2] not in LAYOUTS:
        print("usage: check_slang_layout.py reflection.json "
              f"{'|'.join(LAYOUTS)} [wgsl]")
        return 2

    with open(sys.argv[1], encoding="utf-8") as file:
        reflection = json.load(file)
    # Exclude the dispatch base. Vulkan uses a push constant, WebGPU another group.
    actual = [
        (parameter["name"], binding_index(parameter["binding"]))
        for parameter in reflection["parameters"]
        if parameter["binding"].get("kind") != "pushConstantBuffer"
        and parameter["binding"].get("space", 0) == 0
    ]
    expected = [
        (name, index) for index, name in enumerate(LAYOUTS[sys.argv[2]])
    ]
    if webgpu and sys.argv[2] in WEBGPU_LAYOUTS:
        expected = list(WEBGPU_LAYOUTS[sys.argv[2]].items())
    if actual != expected:
        print(f"unexpected {sys.argv[2]} buffer layout: {actual}")
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
