from .._codec import spatial_predictor

_, PlanarZigzagDecoder = spatial_predictor(
    0x72D70F, "geozl.lossless.planar_zigzag", None, "planar_zigzag_decode", None)
_, MedZigzagDecoder = spatial_predictor(
    0x72D711, "geozl.lossless.med_zigzag", None, "med_zigzag_decode", None)
