# Frame compatibility

Sources: `docs/compatibility.md`, `docs/c-api.md`, `bindings/python/test/golden/`.

## Contents

1. The policy
2. Deploying readers and writers
3. Golden frames
4. Changing the wire format of a shipped codec

## 1. The policy

- **Nothing is stable before 1.0.** A release may change a codec layout, and its readers
  may refuse frames earlier releases wrote. A retired codec that a release wrote loses its
  encoder and keeps its decoder in `core/src/legacy` until 1.0. Superseded layouts, names
  and aliases are deleted, not kept behind a shim.
- **Released CTids are never reassigned** to another codec. An incompatible layout gets a
  new CTid, so an old reader fails to find a decoder instead of decoding garbage, unless
  it replaces the old layout in place before 1.0. `planar_zigzag_pfor` (`0x72D710`) did
  that when it moved to bands and strips, and its earlier frames no longer decode. A
  frame of one block with exceptions parses in both layouts and decodes to wrong samples
  when it spans several rows, which only the content checksum on a CPU catches
  (`docs/compatibility.md`).
  Retired CTids stay reserved in `ctids.h`. `0x72D70F` and `0x72D711` still have
  decoders until 1.0. The other retired CTids have no decoder.
- **Encoders may produce different bytes** in later releases. Do not compare frame bytes or
  hashes across versions; compare decoded data.
- **Older readers may not understand newer codecs.**
- GeoZL frames are OpenZL frames; container compatibility follows OpenZL. The Python
  package supports OpenZL 0.3.x (`openzl>=0.3,<0.4`). Every chain writes OpenZL format 27,
  so frames need an OpenZL 0.3 reader.
- The Python API, the C source API (`geozl/geozl.h`, `geozl/gpu.h`) and the C ABI may change
  in any release before 1.0. Rebuild C applications after an update.

## 2. Deploying readers and writers

- **Upgrade every reader before any writer.** A newer writer may emit a CTid an older
  reader has no decoder for.
- Pin the writer version in data products and record it next to the data (for example
  `geozl.__version__` in the dataset metadata) so readers know the minimum version.
- `geozl.compress` output is deterministic for one version, tile and chain; that is the
  scope in which byte equality means anything.

## 3. Golden frames

- `bindings/python/test/golden/frames/*.zl` hold one frame per wire layout the current
  readers decode. Every GeoZL codec with an encoder is there, with
  each header form and storage mode it writes. The predictors carry a one-plane short
  header and a three-plane long header, `lanes` covers 1, 2, 4 and 8 bytes with both
  lane modes, `nodata` covers the guarded sentinel form and the plain NaN form, and the
  quantizers cover integer and float storage at every float width. One frame carries a
  coefficient comment.
- Four frames marked `"legacy": true` cover the one-plane and three-plane
  headers of `planar_zigzag` and `med_zigzag`, written by an earlier release.
- `tools/write_golden.py` keeps those four and writes the others from deterministic
  integer fields. It checks every frame round trip and, for `lanes` and `quant_sqrt`, the
  header byte that names its layout, so those frames cannot quietly land in another layout.
- `manifest.json` records per frame `codec`, `layout`, `dtype`, `shape`, `written_by`,
  `sha256_frame` and `sha256_decoded`, plus `chain`, the output of `Chain.to_list()`,
  where a chain wrote it, `coeffs` where it carries them and `legacy` for a retained frame.
- `test_golden.py` checks the frame hash and the decoded hash; CI runs it on x86-64 and
  on macOS arm64. The R, Julia and WASM tests decode the same corpus.
- When a layout changes, is added or is removed, add or drop its entry in
  `tools/write_golden.py` and rerun it. Frames it writes carry the current
  version in `written_by`; retained frames keep their earlier writer.

## 4. Changing the wire format of a shipped codec

Checklist from `docs/compatibility.md`:

1. Regenerate the golden corpus with `tools/write_golden.py`, so it holds one frame per
   wire layout the changed readers decode.
2. Confirm an older reader **refuses** the new frame rather than misreading it.
3. Decide whether the change needs a new CTid or only widens which flag values are legal,
   and record the reasoning in `docs/compatibility.md`, not only in the changelog.
4. State in the changelog entry which direction of compatibility survives.
5. Count the redundancy the frame loses: a flag once implied by another field made a bit
   flip detectable; once both values are legal only the checksum remains.

New codecs follow `contributing.md` instead.
