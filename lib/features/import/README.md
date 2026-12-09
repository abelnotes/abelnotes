# Import

Foreign formats become ordinary notebooks. Markdown sources (Obsidian, Notion)
go through the A4 paginator; OneNote, Samsung Notes and Squid Notes keep
their own layout and share `ImportService.importOneNote` (infinite pages for
OneNote, fixed pages when the parsed note carries a page size).

## Samsung Notes (.sdocx)

Pure Dart (`samsung_notes_importer.dart`), so it runs on every platform.
Users get the file from Samsung Notes with *Save as file → Samsung Notes file*.
The format is undocumented; the layout below was read from real files and
cross-checked with the MIT-licensed notes in `bxff/samsung-notes-format`.
No code was taken from either public reverse-engineering project.

- ZIP with `<uuid>.page` per page, `pageIdInfo.dat` (page order),
  `note.note` (title and typed body), `media/mediaInfo.dat` (bind id → file).
- Everything is little-endian. Records are *frames*: u32 size, u16 kind,
  u32 header size, property and field masks (u8 count + bytes), fixed bytes
  up to the header size, then flexible fields in ascending field-bit order.
- Page: layer offset, masks, width/height in px (1080 × 1527, A4 ratio).
  Layers hold object trees: u8 type, u16 children, u32 size (incl. a 32-byte
  trailer). Type 1 = stroke; unknown types are skipped by size.
- Stroke: base frame (kind 0, visible = property bit 3) then frame kind 1.
  Compressed points: f64 x0, y0, then u16 deltas in 1/32 px with a sign bit;
  pressure f32 + u16 deltas / 4096. Style in the flexible part: bit 2 ARGB
  colour, bit 3 pen size in px.
- Pages are drawn one under the other with a 24 px gap (`note.note`), and a
  stroke keeps the coordinates of the page it started on even when it runs
  past the bottom; the importer cuts it there and continues it on the next
  page.
- Typed text lives in `note.note` as one flow over all pages. Pictures are
  object spans at a U+FFFC position; their media id sits in the image fill of
  the shape frame (kind 7, field bit 5). Text sizes are in dp: the importer
  assumes 420 dpi and 1.3 line spacing, so text and picture positions are
  approximate, unlike the ink, which is exact.
- Not imported yet: shapes, tables, voice, PDF backgrounds, pen kinds
  (every stroke becomes a pen, translucent ones a highlighter).

## Squid Notes (.squidnote)

Pure Dart (`data/squid/`), so it runs on every platform. Users get one file
per note from Squid by exporting it as a *Squid Note file*; a `notes.manifest`
picked with them turns the folder tree into tags. The format is
undocumented; the layout below was read from real files.

- ZIP (accepted by content: it holds `note.db`, whatever the extension) with
  `note.json`, `note.db` (SQLite, read by a minimal pure Dart reader: tables
  `note` and `page`, pages ordered by `pageNum`), `data/pages/<id>.page`
  (protobuf) and `data/docs/<sha1>` (a PDF, or a zip of `papyr.json` + SVG =
  built-in template). `notes.manifest` is a zip holding `manifest.json`
  (`folders` and `notes` with `parentId`).
- `.page` is decoded by wire type, without a schema. Field 1 = header:
  `1` background kind, `4`/`5` float32 width/height in cm (0 × 0 =
  unbounded), `1003 {3}` zero-based PDF page index, `1004` = template.
  Field 3 = content: repeated `1` items, each with one inner field;
  `1000` = stroke (`1` ARGB colour as varint, `2` width in cm, `3 {1,2}`
  anchor in cm, repeated `4 {1,2,3}` offset from the anchor in cm and
  pressure 0..1, `5 {1,2,3,4}` bounds as min x, max x, min y, max y). The
  samples are anchor + offset; the anchor itself is drawn only when a
  stroke has no offset (a tap). `1002` = text box (`1` UTF-8, `2` ARGB, `3`
  size in pt, `4 {1,2,3,4}` box as left, right, top, bottom in cm); `1003` =
  image (`2` file name under `data/imgs/`, `3` box as for text, `4` flip x).
  `1001` = shape, read only when it holds an ellipse (`1000 {1 ARGB, 2 width,
  3 4 centre, 5 6 radii, 9 10 start and sweep in degrees}`; a full one is a
  circle shape, an arc a stroke). Pictures go under the ink and text over it.
- Scale: pt = cm × 72 / 2.54; the PDF page has the Squid page's size, and a
  PDF page is sized as in the PDF import. Other pages are clamped to
  40–4000 pt; an unbounded page takes the ink bounds plus a 36 pt margin,
  at least A4 and at most 4000 pt.
- PDF pages are rendered to PNG (150 DPI, less for long PDFs) and the PDF is
  kept under `sources/` for sharp zoom, as in the PDF import.
- Templates are rendered with `flutter_svg` (single or tiled layers, CSS px
  at 96 dpi). `flutter_svg` ignores `<style>` rules, so simple class rules
  are inlined as presentation attributes first; otherwise the planner
  template renders as a black rectangle.
- Not imported: other shapes (counted and reported as skipped; other item
  kinds are ignored), image rotation and cropping, and no PDF text
  layer. A background that cannot be shown leaves the ink on blank paper.
