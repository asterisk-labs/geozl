# The tables of the wavelet codec

[`decode/tables.h`](../../core/src/codecs/wavelet/decode/tables.h) is a long
file of numbers that nobody typed. `train.py` found them in satellite images and
wrote the file. This page says what they are, how they were found and how to
find them again.

## What they are

In Morse code the letter E is one dot and the letter Q takes four signs. A text
gets short because the letters that come often have the short signs, and for
that somebody had to count letters first.

The codec does the same with numbers. A wavelet turns an image into levels, and
most levels are 0, some are 1 or -1 and large ones are rare. So a 0 should take
much less than a bit, and a 200 may take many. The tables say how often each
value comes, counted once over many images. The encoder and the decoder both
have them, so a frame does not bring them along.

One count for all the levels would waste a lot. Where the levels around are
large the next one tends to be large too, and over calm water almost all are 0.
So the codec first looks at the neighbours and expects some size. That
expectation is the context, a number from 0 to 63, and there is a row of counts
for each one.

| Table | What it holds |
| --- | --- |
| `wvt_weight` | How much every neighbour counts in the size that is expected |
| `wvt_freq` | How often each size of a level comes, for every context |
| `wvt_flag` | How often an octet, eight levels of the even or of the odd columns of a row, is all 0 |
| `wvt_sign` | How the signs of the neighbours say if a level is over or under 0 |
| `wvt_right` | How often such a guess of a sign is right |
| `wvt_scale` | How often the scale of a subband is close to its guess |
| `wvt_offset` | How far a coefficient is on average from the level that stands for it |
| `wvt_filter` | A small correction of the image, for calm and for busy places |
| `wvt_inverse` | One over the size of every context, which needs no images |

The comments in `tables.h` say which row and which column is for what.

## How they were found

The levels depend on the tables, because the encoder looks for the levels that
take the fewest bits. So the numbers are found by turns.

1. Every image is compressed at three errors with the tables that are there. The
   codec is built for this with watchers inside, which keep the last levels of
   every tile that gets coded. The ones that are sent are those or very close to
   them.
2. A sample of the levels, each with its neighbours, gives the weights of the
   neighbours for sizes and for signs. The filters and the offsets come from
   what the image lost.
3. The contexts are computed again with the new weights, and then every value is
   counted for `wvt_freq` and `wvt_flag`. Sizes that the images seldom have get
   some help from a smooth curve, so nothing is left without a chance.
4. The images are compressed again with the new tables, and it goes on from the
   first step. Three rounds are usual.

Every product and every range of errors counts the same, so a product with more
images does not win over the others.

## How to run it again

It needs numpy, scipy, a C compiler and a folder with images. Each image is a
`.npy` file of `uint16` with its planes in the order of the bands of its
product. Name the folder of each product after its codec and put one folder for
each place in it.

```
DATA/EcL1C/lima/july.npy
DATA/EcLandsatL2/cusco/2021.npy
```

```bash
python tools/wavelet_tables/train.py DATA
```

It writes `tables.h` at the end and prints after every round how much the images
take. With `--apart` every fifth place stays out of the fit and is printed on
its own, which says how the tables do with places that they have not seen.

New numbers are a new format, and a frame can only be read with the tables that
it was written with. So the change goes in
[`docs/compatibility.md`](../../docs/compatibility.md), `tools/write_golden.py`
has to run again, and `make r-vendor` copies the file for R. The GPU reader
takes the tables from the same file when it starts, so its kernels stay as they
are. Only a table of another size needs a change in
[`wavelet_unpack.slang`](../../core/src/codecs/wavelet/gpu/wavelet_unpack.slang),
which says where each one begins.

To change only a comment of `tables.h`, change it in `train.py` and run it
without `DATA`. The numbers stay as they are.

`PRODUCTS` in `train.py` is a copy of the groups in
[`products.c`](../../core/src/api/products.c). When those change, the copy has
to change too.

## The files

| File | What it does |
| --- | --- |
| `train.py` | Builds the watched codec, runs the rounds, fits and writes the file |
| `watch.c` | Stands between the parts of the encoder and keeps what goes through |
| `watch_levels.c` | Walks over the levels of a tile, counts them and takes samples |
| `watch_filters.c` | Adds up what the fit of the constant filters needs |
| `watch_tables.h`, `watch_tables.c` | The tables as variables, so that new ones can be tried without another build |
