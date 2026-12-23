# Page export: LaTeX and Markdown

`Export` → LaTeX or Markdown turns whole pages into a document: handwriting
becomes text, formulas become LaTeX, circuits become CircuiTikZ (in LaTeX) and
anything else stays a picture of the ink.

## Reading a page (`page_reader.dart`)

1. Typed text, math elements, images and shapes are taken as they are.
2. The ink is cut into blocks by the page layout model (`page_groups.dart`).
3. Blocks that may be a circuit go first to the circuit recognizer, together
   with the small blocks inside their box (labels and values the model cut
   apart), as a lasso around the drawing would take them.
4. The rest goes to the handwriting reader (`text_lines.dart`) or the formula
   recognizer, the more likely first; what neither reads is a picture.
5. Marks (a frame, an underline, an arrow) next to something read are dropped;
   on their own they stay a picture. No other ink is ever dropped.

`flow()` then joins text rows into paragraphs and keeps a formula beside text in
its row.

## Page layout model (`page_groups.dart`)

Hand rules (gaps, line bands, fraction bars) broke on real pages: a wide gap
around `=` split formulas, a formula under a sentence joined it. The model
looks at the whole page instead.

- One node per stroke: size, length, shape (12 resampled points), how crowded
  its neighbourhood is. Sizes are in units of the page's usual letter size, so
  the same model reads a phone page and a 6000-unit PDF page.
- Edges to the 16 nearest strokes (gaps weigh less along the row; the strokes
  written just before and after are always linked), with gaps, overlaps, size
  ratio and writing order.
- Rounds of message passing (linear layers, ReLU, mean), then for each
  edge "same block" and for each stroke its kind: text, formula, circuit,
  drawing, mark. About 2 million parameters, 4 MB as f16; about 0.1 s a page on a desktop.
- The cut (`ce_pages_cut`) joins the most certain pair first and adds up what the two say
  about the rest, so one wrong link does not chain two blocks together.

Graph, net and cut run in the C engine (`packages/circuit_engine/src/page_groups.c`,
bound by `page_net.dart`): off the UI thread, on several cores, and as
WebAssembly in the engine's worker on the web. The widths and the number of
rounds come from the model file, so a larger net is only another asset; the cost
is in the edges (16 a stroke), whose width is separate from the strokes'.

## Text (`text_lines.dart`)

The handwriting reader scales a line to a fixed height, so a block of two lines
or a long slanting line reaches it tiny. A text block is split into rows (the
slope that stacks the letter middles best, then the empty bands between them)
and a row wider than 8 times its height is cut at its widest word gap. The reader
makes far fewer mistakes this way, with the same model.
