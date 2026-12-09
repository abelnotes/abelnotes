#!/usr/bin/env python3
"""Generate the synthetic Squid Notes fixture used by the import tests.

Usage: python3 tool/gen_squid_fixture.py test/import/fixtures/squid
(writes mini.squidnote and many-pages.squidnote into that directory)

Stdlib only. All content is synthetic. Output is deterministic (fixed zip
timestamps, fixed ids). The protobuf layout must stay byte-identical to
`squidPageBytes` in test/import/squid_test_helpers.dart.
"""
import hashlib
import io
import json
import os
import sqlite3
import struct
import sys
import tempfile
import zipfile

NOTE_ID = "00000000-0000-4000-8000-000000000001"
PAGE_IDS = [
    "00000000-0000-4000-8000-0000000000a1",
    "00000000-0000-4000-8000-0000000000a2",
    "00000000-0000-4000-8000-0000000000a3",
]
ZIP_TIME = (2020, 1, 1, 0, 0, 0)


# --- protobuf encoding -----------------------------------------------------
def varint_bytes(v):
    v &= 0xFFFFFFFFFFFFFFFF  # negatives become 64-bit two's complement
    out = bytearray()
    while True:
        b = v & 0x7F
        v >>= 7
        if v:
            out.append(b | 0x80)
        else:
            out.append(b)
            return bytes(out)


def f_varint(field, v):
    return varint_bytes(field << 3 | 0) + varint_bytes(v)


def f_f32(field, v):
    return varint_bytes(field << 3 | 5) + struct.pack("<f", v)


def f_msg(field, payload):
    return varint_bytes(field << 3 | 2) + varint_bytes(len(payload)) + payload


def stroke(x, y, deltas, color=0xFF000000, width_cm=0.05):
    signed = color - (1 << 32) if color & 0x80000000 else color
    s = f_varint(1, signed) + f_f32(2, width_cm)
    s += f_msg(3, f_f32(1, x) + f_f32(2, y))
    for dx, dy, p in deltas:
        s += f_msg(4, f_f32(1, dx) + f_f32(2, dy) + f_f32(3, p))
    return s


def page_bytes(w_cm, h_cm, pdf_page=None, template=False, strokes=()):
    kind = 4 if pdf_page is not None else (5 if template else 1)
    header = f_varint(1, kind) + f_f32(4, w_cm) + f_f32(5, h_cm)
    if pdf_page is not None:
        header += f_msg(1003, f_varint(3, pdf_page))
    elif template:
        header += f_msg(1004, b"")
    content = b"".join(f_msg(1, f_msg(1000, s)) for s in strokes)
    return f_msg(1, header) + f_msg(3, content)


# --- embedded documents ----------------------------------------------------
def minimal_pdf():
    """Hand-written one-page 200x300 pt PDF."""
    objs = [
        b"<< /Type /Catalog /Pages 2 0 R >>",
        b"<< /Type /Pages /Kids [3 0 R] /Count 1 >>",
        b"<< /Type /Page /Parent 2 0 R /MediaBox [0 0 200 300] >>",
    ]
    out = bytearray(b"%PDF-1.4\n")
    offsets = []
    for i, body in enumerate(objs, 1):
        offsets.append(len(out))
        out += b"%d 0 obj\n" % i + body + b"\nendobj\n"
    xref = len(out)
    out += b"xref\n0 %d\n" % (len(objs) + 1)
    out += b"0000000000 65535 f \n"
    for off in offsets:
        out += b"%010d 00000 n \n" % off
    out += b"trailer\n<< /Size %d /Root 1 0 R >>\nstartxref\n%d\n%%%%EOF\n" % (
        len(objs) + 1,
        xref,
    )
    return bytes(out)


def template_zip():
    svg = (
        '<svg xmlns="http://www.w3.org/2000/svg" width="1056" height="816" '
        'viewBox="0 0 1056 816"><style>.c1{fill:none;stroke:#808080;'
        'stroke-width:2px;}</style><path class="c1" d="M48 48H1008V768H48Z"/>'
        "</svg>"
    )
    papyr = {
        "name": "mini-template",
        "pageWidth": 1056,
        "pageHeight": 816,
        "backgroundColor": "#FFFFFF",
        "layers": [
            {
                "src": "mini.svg",
                "width": 1056,
                "height": 816,
                "xFill": "single",
                "yFill": "single",
                "leftMargin": 0,
                "topMargin": 0,
            }
        ],
    }
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w", zipfile.ZIP_DEFLATED) as z:
        for name, data in (
            ("papyr.json", json.dumps(papyr)),
            ("mini.svg", svg),
        ):
            z.writestr(zipfile.ZipInfo(name, ZIP_TIME), data)
    return buf.getvalue()


# --- note.db ---------------------------------------------------------------
def build_db(path, doc_ids, name="Mini", page_ids=PAGE_IDS):
    con = sqlite3.connect(path)
    con.execute("PRAGMA page_size=1024")
    con.executescript(
        """
CREATE TABLE android_metadata (locale TEXT);
INSERT INTO android_metadata VALUES ('en_US');
CREATE TABLE note (id TEXT PRIMARY KEY, name TEXT, created INTEGER,
  modified INTEGER, starred INTEGER, uiMode INTEGER, currentPageNum INTEGER,
  passwordHash TEXT, version INTEGER, trashed INTEGER, parentId TEXT,
  revision INTEGER);
CREATE TABLE page (id TEXT PRIMARY KEY, noteId TEXT, created INTEGER,
  modified INTEGER, pageNum INTEGER, offsetX REAL, offsetY REAL, zoom REAL,
  fitMode INTEGER, documentId TEXT);
CREATE TABLE document (documentId TEXT PRIMARY KEY, noteId TEXT,
  encryptedPassword TEXT);
CREATE TABLE folder (id TEXT PRIMARY KEY, name TEXT, parentId TEXT);
CREATE TABLE image (id TEXT PRIMARY KEY, noteId TEXT, pageId TEXT);
CREATE TABLE manifest (key TEXT PRIMARY KEY, value TEXT);
"""
    )
    con.execute(
        "INSERT INTO note VALUES (?,?,?,?,?,?,?,?,?,?,?,?)",
        (NOTE_ID, name, 1577836800000, 1577836800000, 0, 0, 0, None, 1, 0, None, 1),
    )
    for i, (pid, doc) in enumerate(zip(page_ids, doc_ids)):
        con.execute(
            "INSERT INTO page VALUES (?,?,?,?,?,?,?,?,?,?)",
            (pid, NOTE_ID, 1577836800000, 1577836800000, i, 0.0, 0.0, 1.0, 0, doc),
        )
    for doc in doc_ids:
        if doc:
            con.execute("INSERT INTO document VALUES (?,?,?)", (doc, NOTE_ID, None))
    con.commit()
    con.close()


def write_zip(out_path, entries):
    with zipfile.ZipFile(out_path, "w", zipfile.ZIP_DEFLATED) as z:
        for name, data in entries:
            z.writestr(zipfile.ZipInfo(name, ZIP_TIME), data)


def many_pages(out_path, count=120):
    """120 blank pages: note.db spans several 1 KB pages, so it has an
    interior b-tree page (type 0x05), which the mini fixture never needs."""
    ids = ["00000000-0000-4000-8000-%012x" % (0xB00 + i) for i in range(count)]
    blank = page_bytes(0.0, 0.0)
    with tempfile.TemporaryDirectory() as tmp:
        db_path = os.path.join(tmp, "note.db")
        build_db(db_path, [None] * count, name="Many", page_ids=ids)
        with open(db_path, "rb") as f:
            db = f.read()
    note_json = json.dumps({"id": NOTE_ID, "name": "Many", "version": 1})
    entries = [("note.json", note_json.encode()), ("note.db", db)]
    entries += [(f"data/pages/{pid}.page", blank) for pid in ids]
    write_zip(out_path, entries)


def main(out_dir):
    pdf = minimal_pdf()
    tpl = template_zip()
    pdf_id = hashlib.sha1(pdf).hexdigest()
    tpl_id = hashlib.sha1(tpl).hexdigest()
    diag = [(1.0, 1.0, 0.5), (1.0, 1.0, 0.7), (1.0, 1.0, 0.9)]
    pages = [
        page_bytes(7.0556, 10.5833, pdf_page=0, strokes=[stroke(1.0, 1.0, diag)]),
        page_bytes(27.94, 21.59, template=True),
        page_bytes(0.0, 0.0, strokes=[stroke(2.0, 2.0, diag, color=0xFFFF0000)]),
    ]
    with tempfile.TemporaryDirectory() as tmp:
        db_path = os.path.join(tmp, "note.db")
        build_db(db_path, [pdf_id, tpl_id, None])
        with open(db_path, "rb") as f:
            db = f.read()
    note_json = json.dumps({"id": NOTE_ID, "name": "Mini", "version": 1})
    entries = [("note.json", note_json.encode()), ("note.db", db)]
    for pid, data in zip(PAGE_IDS, pages):
        entries.append((f"data/pages/{pid}.page", data))
    entries.append((f"data/docs/{pdf_id}", pdf))
    entries.append((f"data/docs/{tpl_id}", tpl))
    write_zip(os.path.join(out_dir, "mini.squidnote"), entries)
    many_pages(os.path.join(out_dir, "many-pages.squidnote"))


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit("usage: gen_squid_fixture.py OUT_DIR")
    main(sys.argv[1])
