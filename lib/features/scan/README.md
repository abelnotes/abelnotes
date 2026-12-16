# Scanner

"Scan notes" (page menu and More sheet) opens the scanner; the review
then inserts the sheet as a picture or converts it to ink (one entry: a
second "Photo of notes as ink" entry did the same thing). With a live camera (Android, iOS, the web) the sheet is found
in the preview as it moves; elsewhere (Linux, Windows, macOS desktops, a
browser without camera access, a denied permission) a picture is picked
and goes through the same review. The review straightens the sheet, gives
it the scan look, and inserts it as a picture or converts it to ink
(`../canvas/data/photo_ink/`, which reads boards too).

## Pieces
- `data/scan_frame.dart`: camera frames (YUV 420, NV21, BGRA, RGBA) to a
  small upright RGBA copy. Each output pixel averages up to 3x3 source
  pixels so thin ink keeps some contrast; the turn comes from the sensor.
- `../canvas/data/photo_ink/photo_scan.dart` (part of photo_ink, it shares
  its filters): the sheet net, polarity, board to paper, `findSheet`, `lookAtFrame`,
  `straightenRgba`, `scanLook`.
- `data/scan_tracker.dart`: frames over time, hints and the countdown.
- `data/scan_worker*.dart`: one isolate on native platforms; a frame that
  arrives while the last one is still looked at is dropped. The web has no
  isolate here: frames are read every 150 ms and looked at inline.
- `presentation/scan_camera*.dart`: the camera plugin on phones (1080p
  preview and frames; the still reopens the camera at full sensor size,
  since at 1080p a sheet is ~900 px wide and thin handwriting loses its
  short marks in photo to ink), `getUserMedia` on the web (the still is a
  real photo, `ImageCapture`, where the browser has it, else a video frame
  with the stream raised to its largest size), none on desktops.
- `presentation/scan_screen.dart` (live), `scan_review_screen.dart`.

## Paper or board
Near the middle of the picture, each pixel is compared with its block's
median (blocks of 1/24 of the long side; the background is most of any
block). Ink is a thin line darker than that, chalk a thin line lighter.
Blocks beside a step in the medians (a shadow's edge, the sheet's edge) are
skipped, which is what made a plain brightness rule call shaded paper a
board. Read on a copy 512 px long: thin chalk on a far board loses its
contrast at 256. A blank surface is a board when its median grey is dark.
Either sign must win 4 to 1 with at least 12 pixels.
Live, the polarity flips only after two more frames agree than disagree.

## Board to paper
An opening (min then max over 6 pen widths, on a copy 8x smaller) is the
board without the chalk; glare and eraser haze are wider than chalk and
stay in it. The board is the component holding most of the middle that is
darker than its median plus a third of the way to white, holes (glare
spots) filled. On it, chalk = rise over the board level divided by the
chalk's 90th percentile; the page becomes white with chalk as ink of its
hue: grey chalk black, coloured chalk its hue at half value. The wall,
frame and desk become dark, so the paper sheet finder takes the board as
the sheet. In photo to ink the highlighter step is skipped on boards and
colours map by hue (`chalkClass`): white black, yellow orange, pink red,
blue blue, green green.

## Sheet finding
`photo_ink`'s finder (paper = bright and grey, Otsu, largest region, four
longest sides of the simplified hull, sides refitted) with its kernels and
tolerances scaled from 512 px, so it runs on 256 px live frames. A refitted
corner may now move up to 3% of the frame,
since the simplified hull can cut a corner of a tilted sheet.

## Edge finder
When the brightness finder sees no sheet (light desk, sheet or board
running off the frame) the sides come from straight edges instead
(`photo_scan_edges.dart`): luma blurred twice 3x3, Sobel, edge pixels the
strongest eighth (at least 24), a Hough transform in 2 degree bins where
each pixel votes only within 6 degrees of its gradient, up to 8 peaks per
family (near horizontal, near vertical). The frame's own sides join the
candidates, at most two per quad. Each quad of two of each kind must be
convex, inside the frame (3% slack), cover 15% of it live (20% on a still),
keep opposite sides within 15 degrees, and have every real side on edges
across it for half its length. Score: edge support over the perimeter
(frame sides count 0.3) times the square root of the area share.
A board filling the view is outlined as the whole frame.

## The net judges the guesses
When the sheet net sees a compact sheet without four clean sides, the
brightness and edge finders still get a try, but a quad must hold 98% of the
net's sheet and be at least 80% sheet. Without this a line of squared paper
passed for the top of a sheet running off the frame and half the page was cut
away. On 63 labelled photos, stills losing over 5% of the sheet: 13 before,
0 after; live frames 17 and 1; no good outline lost. With no quad left the
review opens on the whole picture.

## Live hints and auto capture
- Steady: corners moved less than 1.2% of the frame since the last frame
  and the frame is at least 0.35 of the sharpest recent one (mean squared
  Laplacian; the maximum decays 3% a frame).
- Auto capture after 0.9 s steady (on by default, remembered), drawn as the
  outline tracing itself from the top-left corner and a ring on the
  shutter, under the word "Auto" with its state (an icon alone read as
  nothing).
- Too dark: median grey of the sheet under 0.22 (paper only). Glare: more
  than 3% of it blown out.
- Lost sheet: kept for two frames, so it does not flicker.
- Camera: focus and exposure metered on the sheet's centre every 1.5 s;
  one stop down on a board, where auto exposure lifts the dark board and
  burns the chalk.

## Review
The still is re-detected at 512 px, the live quad is used when that finds
nothing (mapped from the 16:9 preview onto the 4:3 still's centre). When a sheet was found the review opens on the result: nobody
should have to drag corners for a sheet the app already sees. Edges is one
tap away (corners dragged with a 2.5x loupe above the finger); with no
sheet found the review opens there, on the whole picture. The still is kept at up to 4096 px and the result straightened to at most
3500 px (A4 at 300 dpi); the review shows a 1600 px copy and the stored one is
made when the user inserts it. The result comes in the scan look (paper evened out: each channel over its closing,
then a quarter darker toward the ink; boards as above) or the original,
turned in quarter steps, and stored as a JPEG (quality 85). The scan look
whitens paper within 6% of its level (the coarse level otherwise left faint
bands) and the outermost 0.4% (a sliver of desk or board frame).
Yellow chalk comes out amber, which photo to ink maps to orange on paper
as well, so "Convert to ink" on a stored board scan keeps it.

## Known limits
- Squared paper filling the view has no straight side: whole picture.
- Board polarity needs some writing or a dark board; an empty light-grey
  whiteboard reads as paper (which is right for a whiteboard).
- Desktop camera plugins give no frames: desktops pick a picture.
- The web reads frames on the UI thread, 256 px, about 7 a second at most.
