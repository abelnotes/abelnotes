# Formula model: model card

`assets/models/math_ink.ablm`, the model behind Recognize on a lasso formula (formula
recognition, Beta).

| | |
|---|---|
| sha256 | `088707f2bbaf0e39556e9c2b3cf56b2e6fb4f48c78e9868971a17dbdbe952fb2` |
| Size | 7,909,632 bytes |
| Architecture | Transformer encoder-decoder, 4 + 4 layers, d_model 256, 8 heads, 7.77M parameters, 228 LaTeX tokens |
| Input | pen strokes as point features (`ml/src/features.py`), no image |
| Weights | int8 storage (one scale per output channel), float32 inference; `ml/quantize.py` |
| Licence | CC BY-SA 4.0 |

## Origin

Trained from scratch on synthetic expressions and real handwriting, some of
it formulas that volunteers wrote and gave for training the models. Thank you
to everyone who took part.

Third-party sources:

| Source | Terms |
|---|---|
| HWRT, handwritten symbols | ODbL 1.0, Martin Thoma, [zenodo.org/records/50022](https://zenodo.org/records/50022) |
| MathWriting, LaTeX labels only | CC BY-SA 4.0 |

MathWriting's ink is licensed for non-commercial use only and never went
into this model, nor did CROHME (same licence). The handwriting was used with
its authors' permission, volunteers' included, and is not redistributed.

## Results

Short formulas are usually read right. Long expressions are the weak spot,
and handwriting unlike the one it has seen does worse. The app shows the
result next to the original, and one undo brings the ink back.

## Limits

One expression per selection, up to about 190 tokens, maths only (no prose
around it).
