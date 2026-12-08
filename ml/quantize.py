"""Narrows the weights of a shipped .ablm or .abnn file for storage.

    python ml/quantize.py IN OUT [--f16 NAME ...] [--min 1024] [--dequant OUT.npz]

Every float tensor with at least --min values and two or more dims becomes int8
with one symmetric float32 scale per output channel; names given to --f16 (glob
patterns) become float16 instead; everything else keeps its stored dtype. The
engines widen all of it back to float32 once at load, so inference is unchanged
apart from the rounding. --dequant writes the widened tensors (by name) so a
bench can score exactly what the app will run. Format notes:
packages/circuit_engine/README.md.
"""
from __future__ import annotations

import argparse
import fnmatch
import json
import struct
import sys
from pathlib import Path

import numpy as np

ALIGN = 16


def quant_i8(w: np.ndarray, axis: int) -> tuple[np.ndarray, np.ndarray]:
    """Symmetric per-channel int8 along `axis`: returns (scales f32, q int8)."""
    moved = np.moveaxis(w.astype(np.float32), axis, 0).reshape(w.shape[axis], -1)
    peak = np.abs(moved).max(axis=1)
    scale = np.where(peak > 0, peak / 127.0, 1.0).astype(np.float32)
    shape = [1] * w.ndim
    shape[axis] = -1
    q = np.clip(np.rint(w / scale.reshape(shape)), -127, 127).astype(np.int8)
    return scale, q


def dequant_i8(scale: np.ndarray, q: np.ndarray, axis: int) -> np.ndarray:
    shape = [1] * q.ndim
    shape[axis] = -1
    return (q.astype(np.float32) * scale.reshape(shape)).astype(np.float32)


class Policy:
    def __init__(self, f16: list[str], min_values: int):
        self.f16, self.min = f16, min_values

    def pick(self, name: str, arr: np.ndarray) -> str:
        if arr.dtype.kind != "f":
            return "keep"
        if any(fnmatch.fnmatchcase(name, p) for p in self.f16):
            return "f16"
        if arr.ndim >= 2 and arr.size >= self.min:
            return "i8"
        return "keep"


# ---------------- ABLM (Dart reader: model_file.dart) ----------------

def ablm(src: bytes, policy: Policy, axis_of) -> tuple[bytes, dict, list]:
    version, jlen = struct.unpack_from("<II", src, 4)
    header = json.loads(src[12:12 + jlen])
    base = 12 + jlen
    np_dt = {"f16": np.float16, "f32": np.float32, "i32": np.int32}
    blobs, entries, offset, widened, log = [], [], 0, {}, []
    for e in header["tensors"]:
        raw = src[base + e["offset"]: base + e["offset"] + e["bytes"]]
        arr = np.frombuffer(raw, np_dt[e["dtype"]]).reshape(e["shape"])
        how = policy.pick(e["name"], arr)
        ent = {k: v for k, v in e.items() if k not in ("offset", "bytes")}
        if how == "i8":
            axis = axis_of(e["name"], arr)
            scale, q = quant_i8(arr, axis)
            data = scale.astype("<f4").tobytes() + q.tobytes()
            ent.update(dtype="q8", axis=axis)
            widened[e["name"]] = dequant_i8(scale, q, axis)
        elif how == "f16":
            data = arr.astype("<f2").tobytes()
            ent["dtype"] = "f16"
            widened[e["name"]] = arr.astype(np.float16).astype(np.float32)
        else:
            data = raw
            if arr.dtype.kind == "f":
                widened[e["name"]] = arr.astype(np.float32)
        pad = (-offset) % ALIGN
        blobs.append(b"\0" * pad)
        offset += pad
        ent.update(offset=offset, bytes=len(data))
        entries.append(ent)
        blobs.append(data)
        offset += len(data)
        log.append((e["name"], e["dtype"], how, arr.size))
    header["tensors"] = entries
    header["storage_dtype"] = "q8"
    blob = json.dumps(header, separators=(",", ":")).encode()
    blob += b" " * ((-(12 + len(blob))) % ALIGN)
    out = b"ABLM" + struct.pack("<II", version, len(blob)) + blob + b"".join(blobs)
    return out, widened, log


def ablm_axis(name: str, arr: np.ndarray) -> int:
    # torch Linear [out, in], Conv [out, in/g, k...], Embedding [vocab, d]:
    # the output channel is the first dim in every tensor these models store.
    return 0


# ---------------- ABNN (C reader: abnn.c) ----------------

OP_CONV, OP_GEMM, OP_MATMUL = 0, 12, 13
A_TRANS_B = 11


class Rd:
    def __init__(self, b: bytes):
        self.b, self.at = b, 0

    def take(self, fmt: str):
        v = struct.unpack_from("<" + fmt, self.b, self.at)
        self.at += struct.calcsize("<" + fmt)
        return v if len(v) > 1 else v[0]


def abnn(src: bytes, policy: Policy) -> tuple[bytes, dict, list]:
    r = Rd(src)
    assert src[:4] == b"ABNN"
    r.at = 4
    version, n_values, n_inits, n_nodes = r.take("IIII")
    if version == 1:
        r.take("ii")
    else:
        n_in = r.take("I")
        r.take(f"{n_in}i")
        r.take("i")
    head = src[:r.at]
    inits = []
    for _ in range(n_inits):
        vid, dt, nd = r.take("iBB")
        dims = [r.take("q") for _ in range(nd)]
        n = int(np.prod(dims)) if nd else 1
        assert dt in (0, 1), "input already narrowed"
        width = 4 if dt == 0 else 8
        arr = np.frombuffer(src, "<f4" if dt == 0 else "<i8", n, r.at).reshape(dims)
        r.at += n * width
        inits.append((vid, dt, dims, arr))
    nodes_raw = src[r.at:]
    # Which axis is the output channel depends on the consumer.
    axis_for: dict[int, int] = {}
    while r.at < len(src):
        op, n_in = r.take("BB")
        ins = [r.take("i") for _ in range(n_in)]
        n_out = r.take("B")
        r.take(f"{n_out}i")
        attrs = {}
        for _ in range(r.take("B")):
            key, typ = r.take("BB")
            if typ == 0:
                attrs[key] = r.take("q")
            elif typ == 1:
                k = r.take("B")
                attrs[key] = [r.take("q") for _ in range(k)]
            else:
                attrs[key] = r.take("f")
        if len(ins) > 1 and ins[1] >= 0:
            if op == OP_CONV:
                axis_for.setdefault(ins[1], 0)
            elif op == OP_MATMUL:
                axis_for.setdefault(ins[1], -1)
            elif op == OP_GEMM:
                axis_for.setdefault(ins[1], 0 if attrs.get(A_TRANS_B, 0) else 1)
        for i in ins:
            if i >= 0 and (op not in (OP_CONV, OP_MATMUL, OP_GEMM) or i != ins[1]):
                axis_for[i] = -99  # also read elsewhere: leave it alone
    out = bytearray(head)
    widened, log = {}, []
    for vid, dt, dims, arr in inits:
        how = policy.pick(f"v{vid}", arr) if dt == 0 else "keep"
        axis = axis_for.get(vid, -99)
        if how == "i8" and axis == -99:
            how = "f16" if arr.size >= policy.min else "keep"
        if how == "i8":
            axis %= arr.ndim
            scale, q = quant_i8(arr, axis)
            out += struct.pack("<iBB", vid, 2, len(dims)) + struct.pack(f"<{len(dims)}q", *dims)
            out += struct.pack("<B", axis) + scale.astype("<f4").tobytes() + q.tobytes()
            widened[f"v{vid}"] = dequant_i8(scale, q, axis)
        elif how == "f16":
            out += struct.pack("<iBB", vid, 3, len(dims)) + struct.pack(f"<{len(dims)}q", *dims)
            out += arr.astype("<f2").tobytes()
            widened[f"v{vid}"] = arr.astype(np.float16).astype(np.float32)
        else:
            out += struct.pack("<iBB", vid, dt, len(dims)) + struct.pack(f"<{len(dims)}q", *dims)
            out += arr.tobytes()
        log.append((f"v{vid}", "f32" if dt == 0 else "i64", how, arr.size))
    out += nodes_raw
    return bytes(out), widened, log


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("src", type=Path)
    ap.add_argument("dst", type=Path)
    ap.add_argument("--f16", action="append", default=[], help="glob of tensor names kept f16")
    ap.add_argument("--min", type=int, default=1024, help="smallest tensor made int8")
    ap.add_argument("--dequant", type=Path, help="also write the widened tensors (.npz)")
    ap.add_argument("-v", action="store_true")
    a = ap.parse_args()
    src = a.src.read_bytes()
    pol = Policy(a.f16, a.min)
    if src[:4] == b"ABLM":
        out, widened, log = ablm(src, pol, ablm_axis)
    elif src[:4] == b"ABNN":
        out, widened, log = abnn(src, pol)
    else:
        sys.exit("not an ABLM or ABNN file")
    a.dst.write_bytes(out)
    if a.dequant:
        np.savez(a.dequant, **widened)
    counts: dict[str, int] = {}
    for name, dt, how, n in log:
        counts[how] = counts.get(how, 0) + n
        if a.v:
            print(f"  {name:40s} {dt:4s} -> {how:4s} {n}")
    print(f"{a.src.name}: {len(src) / 1e6:.2f} MB -> {a.dst.name}: {len(out) / 1e6:.2f} MB  "
          + "  ".join(f"{k} {v / 1e6:.2f}M" for k, v in sorted(counts.items())))


if __name__ == "__main__":
    main()
