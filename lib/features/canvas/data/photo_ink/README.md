# Photo to ink

A photo of handwritten paper notes becomes centre-line strokes on the page
(image menu "Convert to ink", or "Photo of notes as ink" in the page menu).
The strokes are ordinary page ink, so the handwriting search indexes them.

`photo_ink.dart` is pure Dart (no Flutter, no FFI): it runs in an isolate on
native platforms and on the main thread on the web. Which pixels are ink is
decided by a small segmentation net (`assets/models/photo_ink.abnn`, step 4)
run by the app's C engine: `ink_net_ffi.dart` in the same isolate on
Android, iOS, Linux, Windows and macOS, `ink_net_web.dart` as WebAssembly in
the engine's worker on the web (`photoInkStage` splits the trace around the
net there). Only when the engine or the model does not load does the trace
fall back to the heuristic threshold (steps 4h-6h), and the log says so.
`photo_ink_strokes.dart` decodes, places the result over the picture's box
and picks pen colours.

## Steps
0. **Board.** A photo of a blackboard (light lines on a dark surface) is
   turned into paper first: the board white, chalk as ink of its hue, the
   wall dark; the highlighter step is skipped and colours map by hue.
   How it is told from paper and the numbers: `../../../scan/README.md`.
   `photo_scan.dart` also holds the scanner's sheet finding on live frames.
1. **Sheet.** A small net (`assets/models/photo_sheet.abnn`, the ink net's
   architecture on the whole photo at 256 px, `photo_sheet.dart`) marks the
   paper. Four straight sides holding all of it: the sheet is straightened.
   Otherwise the photo stays as it is and ink outside every paper in view is
   dropped. A ragged region (a facing page half seen) is a guess and drops
   nothing. The scanner uses the same net, live and on the still.
   Boards, and an app without the model, use brightness: on a 512 px copy, paper = bright and grey (V - 0.8 S, Otsu);
   the largest region's outline is simplified and its 4 longest sides are
   extended to meet, so a shadow or a finger cutting a corner does not move
   it; each side is then refitted to the outline points along it. No quad
   when a side runs along the frame (sheet cropped) or the corners are not
   near right angles: the photo is traced as it is. A found sheet is
   straightened and the result keeps its proportions in the picture's box.
2. **Scale.** The net takes a first look at a 2400 px working size and the
   pen's width is read from its ink (area over outline, less the mask's own
   blur): measured on everything dark, as boards and the fallback still do on
   a 1600 px copy, a grid thinner than the pen passed for the pen. Then the picture is resized so the pen is
   6-8 px wide (at most 4800 px long), the grey upsampled cubic (not linear): on a 1600 px photo the
   gaps inside N, M, E, K are 1-2 px and only survive at this scale.
3. **Paper level.** A grey closing (max then min filter, 6 pen widths)
   removes the ink and keeps shadow edges, unlike a plain max filter, which
   left a dark band along a sun shadow's edge. Measured per channel on a copy
   a few times smaller (it is smooth). Darkness = 1 - grey / paper level.
4. **Ink net.** The straightened sheet as photographed (a board not
   converted), resized to half the working scale (pen about 3 px, cubic),
   goes through a depthwise-separable U-Net (37k weights, 0.15 MB f32;
   encoder to 1/16 with dilated blocks, so it sees several grid cells around
   a pixel) that gives paper / ink / highlighter for each pixel at the
   working scale (12 outputs = 3 classes x 2x2 sub-pixels). The engine runs
   it in tiles of 768 with 64 px overlap (`abnn_inkseg`). Ink pixels (the
   sheet's rectified 1% edge cleared) are the mask of steps 7-8;
   highlighter is where it covers half of a block of the small copy and is
   traced apart as before. It replaces the darkness thresholds, the ruling
   profiles, the highlighter tint test, the "far darker than the sheet"
   desk test and the board conversion for the mask: grids, ruled lines,
   desks, cables and shadows are simply not ink to it, while a fraction bar
   lying on a grid line is. The colour of each stroke still comes from step 9.

   Four more outputs mark the middle of each pen line (class bit 4): step 8
   thins those instead of the mask, so cursive strokes that touch stay apart.

4p. **Printed text.** A typeset page traced as handwriting gives garbage
   (glyph skeletons). A second small net (`assets/models/photo_print.abnn`,
   21k weights, 87 KB) reads only the ink net's mask, as ink pixels per 4x4
   block of the working scale, and gives a "printed" probability per 16x16
   working pixels; it sees about half a page around a pixel (dilated blocks
   at 1/16), so it judges the layout: straight baselines, even letter
   heights and spacing, justified margins, tables. It runs in tiles of 384
   with 64 overlap (bounded memory on phones and in
   WebAssembly): `printNetInput` / `printTiles` / `printAssemble`, native
   through `abnn_run` (`ink_net_ffi.dart`), on the web as `abnnRun` in the
   engine worker; the strokes are identical on both. Each ink component is
   printed when its mean probability reaches `printMin` (0.9: handwriting
   taken for print loses its strokes, so the bar is above even); a large
   component that is clearly both (a third sure print, a third sure
   handwriting) is split pixel by pixel. First the page's share of print is
   read from the cells the net is sure of (`_pageShift`) and a mostly printed
   page leans to print: a lone formula on an exam sheet stays type. Printed pixels are grouped into
   blocks (6 x 4 pen widths across gaps); a block under 12 pen widths
   squared goes back to the handwriting. Each block becomes a picture
   (`PhotoPicture`, `_printedPictures`): alpha = the darkness ramped between
   0.15 and 0.6 of the print's own ink level, near the printed ink only and
   clear under the handwriting, colour = photo over paper, squared (deeper),
   at the working scale (at most 2400 px a side). The canvas puts the
   pictures where the photo was, under the traced strokes, in the same undo
   step. Without the model (or if it fails) everything is traced as before.
   A blackboard (step 0) is all handwriting: the classifier does not run.

Without the net (engine or model missing), the heuristic threshold:

4h. **Not ink.** Highlighter (light, strongly coloured, paper measured over a
   window 3x wider since its bands are wider than the pen) is taken out of
   the ink and traced apart as highlighter strokes, only where the paper
   level is that of the sheet (wood and cloth look tinted against
   themselves). Background far darker than the sheet is dropped.
5h. **Threshold.** Hysteresis on darkness (0.30 / 0.55 of the page's ink
   level, its 90th percentile), then a pixel must be at least 0.55 of the
   darkest ink within 2 pen widths: gaps between close strokes and small
   loops (e, a, o) stay open.
6h. **Ruling.** Per strip of 1.5% of the page, along the page's dominant
   angle, the median darkness of each row is a profile; rows peaking above
   the strip's own noise floor (median + 6 deviations) are linked across
   neighbouring strips (a line drifts or bends) into chains reaching 40% of
   the page; four or more chains = ruling, both directions. The median
   ignores writing crossing a line; the old full-row mask missed rulings as
   thick as the pen and faint ones under noise (real lined photos kept every
   line). Each chain's darkness and thickness are its medians over the
   strips; its pixels lighter than max(1.4x the line, line + 0.35 of the way
   to the ink) go, ink crossing it stays. A single long ink line (fraction
   bar, box) is not a ruling.
7. **Clean-up.** 3x3 majority, pinholes filled, specks under half a pen
   squared dropped, components touching the frame dropped unless they are as
   thin as the pen (writing cut by the frame stays), nothing traced along
   the frame itself (a grid line or sheet edge there).
8. **Lines.** Where ink is clotted (strokes that touch) the skeleton comes from the net's centre lines, elsewhere from the ink itself.
   Without: ink deeper than 1.5 half pen widths (half = median ridge
   distance), lighter than the line around it, in a component spanning 3 pen
   widths is a loop the photo filled
   (o, a, e, the bowl of d): a hole is cut there, so it thins to a ring and
   not to a stub (the main OCR loss before). Zhang-Suen skeleton, staircases
   removed; spurs shorter than 0.8 pen widths off a junction pruned; branches
   a pen ran straight through a junction are joined (a crossing is two
   strokes, not four): the direction is taken past the blot, and has to point
   at the other branch. Thinning splits most crossings into two junctions a
   short bridge apart: up to 1.7 pen widths they are one, its four branches
   are paired as a whole and strokes passing the bridge both get it; lone dots stay (i dots, punctuation). smoothed (8b).
   Paths up to 6 pen widths long (bars, hooks, rings) join a longer path of
   the same colour they touch as a there-and-back detour: strokes stay letter
   sized like pen strokes (traced/true stroke count 1.9 -> 1.0), which the
   search's line grouping needs (it uses the median stroke height).
   Douglas-Peucker 0.12 px. Width = twice the median distance to paper.
   Strokes are ballpoint ink: the search skips technical lines.
8b. **The pen's line** (`photo_smooth.dart`). A skeleton runs on whole
   pixels: thinned straight into strokes it trembled and curves came out as
   polygons. Across each point the photo's grey gives the middle of the ink
   between pixels (above 0.4 of the line's darkness, so a grid line does not
   pull it); then the curve with the least bending near those middles is
   solved for, twice. Where no clean line lies across (a crossing, a
   touching stroke) the point counts 30%: the curve carries on through (less, and it slid
   off small letters in grainy chalk).
   Bends shorter than about a pen width are noise.

9. **Colour.** Each stroke's ink over the paper level, median of its darker
   half, with the paper mixed into a thin line taken out (`fullInk`), evened
   out with neighbours on the line of nearly the same tint (`evenInk`: a pen
   changes between words), mapped to black / blue / red / green; when one
   covers 98% of the ink, all strokes take it.

9b. **Pressure.** Along each line the photo's grey is summed across it, out
   to the first valley on each side: the ink there, finer than the mask's
   whole pixels. Median and mean filtered (a crossing is a short spike), it
   becomes the ballpoint's pressure (`photo_pressure.dart`).

10. **Sheet edge.** A scan whose outline was found a little too large, or a
   photo whose sheet was not found (a found sheet is the picture, so this
   step is skipped then), keeps a band of desk with the sheet's
   edge (its shadow or curl) as one long dark line; the net traces it like
   a wire. Per side of the picture, the traced strokes in its outer tenth
   are fitted with a line (pairs of points far apart, slope under 8 degrees)
   and then a gentle curve (a curled edge), within 2 pen widths. It is the
   sheet's edge only when strokes running along it (half their length near
   it and parallel to it: a written line zigzags) cover half the side and
   reach both ends (within 5%: an edge runs off the picture or into a
   corner, a wire or an underline stops short at the margins), and the ink
   beyond it is under a tenth of the ink on it (a margin line or a ruled
   line has writing beyond it: a traced red margin with exercise numbers
   left of it stays). The line, everything beyond it and every part of a
   stroke within 2 pen widths of it go; strokes crossing it keep their
   part on the sheet. Geometry only, on the strokes, so the native and web
   paths do the same.

11. **Faint specks.** Writing on the back shows through, dents and paper grain
   too: the net marks some of it as dots. A mark under 5 pen widths long and
   under 0.3 of the darkness of the 15 nearest longer strokes (their median)
   goes. Real dots and commas are as dark as the writing they belong to (median
   0.93 of it, the false ones 0.17), and a pencil dot among pencil words stays.
   Not on blackboards.

## In C
The whole of it (sheet warp, net, print split, skeleton, pen line, colour,
pressure) runs in the native engine: `packages/circuit_engine/src/photo_trace.c`,
on every core, and as WebAssembly in a worker of its own in the browser.
`photo_plan.dart` settles size and scale, the engine returns the strokes. The
Dart steps above are the reference and the fallback when the engine is missing:
a change to one is a change to both (`test/photo_trace_test.dart` holds them
together). A page takes about 0.55 s instead of 2.6 on a desktop, 1.7 s instead
of 3.5 in a browser.

## Credits
Some of the handwriting used to make the three nets was generated with [PenGPT](https://github.com/greydanus/pengpt) (Sam
Greydanus, Apache-2.0). Neither its weights nor its data ship with
AbelNotes. Notice: `assets/licenses/photo_ink_NOTICE.txt`.

## Known limits
- A cable or a long dark object on the desk inside the straightened picture
  can be traced (the old desk test dropped it).
- Faint writing on bent lined paper can leave short dashes of the ruling
  next to it; a scanner-app look can leave small false highlighter dots.
- Printed text is kept as a picture, not turned into text. Very neat,
  even handwriting in block capitals can be taken for print (a name on a
  printed form); the picture then keeps it as it was.
- A photo turned 90 degrees is traced sideways: rotate the picture first.
