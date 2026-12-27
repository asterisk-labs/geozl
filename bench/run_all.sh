#!/bin/sh
# Run the benchmark suite on the backend selected with BACKEND.
# Choose metal, cuda or vulkan. REAL points to a file with 24 raw cells.
set -e
cd "$(dirname "$0")"
B=${BACKEND:-cuda}
REAL=${REAL:-build/cells24.u16}
run() {
  label=$1; shift
  echo "### $label"
  "$@" | grep -E "^(data|blocks|lanes|cpu|plan|device|passes|gpu|check)"
}
for input in synthetic "$REAL"; do
  name=$([ "$input" = synthetic ] && echo synthetic || echo "real S2 L1C")
  for codec in planar_zigzag_pfor planar_zigzag_lanes; do
    kernels=./build/$([ $codec = planar_zigzag_pfor ] && echo pfor || echo pivco)_$B
    run "$codec uint16, rumi tiles 176, $name" $kernels --input "$input" --cells 24 --modules build/modules --reps 30
    run "$codec uint16, whole cells 1056, $name" $kernels --input "$input" --cells 24 --mode cell --modules build/modules --reps 30
    run "$codec uint8, rumi tiles 176, $name" $kernels --input "$input" --cells 24 --u8 --modules build/modules --reps 30
    run "$codec uint16 decoder from frames, rumi tiles 176, $name" ./build/decode_$B --codec $codec --input "$input" --cells 24 --modules build/modules --reps 30
  done
done
