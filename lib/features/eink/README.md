# E-ink display

Android e-ink tablets (Onyx BOOX, Bigme, Meebook, Boyue/Likebook, Hisense
A-series phones and others) redraw slowly and in few greys. Animations leave
ghosts, blur and translucency turn into grey mush, light greys vanish, and
overscroll effects smear. Settings → General → E-ink display (Auto / On /
Off, default Auto) switches to a look built for those panels.

## What changes

- **Palette** `HwPalette.einkMono`: white surfaces, black text, mid greys no
  lighter than ~60 %, black accent. It replaces the chosen theme while active.
- **Materials**: `HwGlass` is a solid white surface with a 1 px black border,
  shadows are gone (`hwShadow*` return nothing, `hwEinkBorder` draws the
  outline where a shadow used to separate a surface), the library bar has no
  blur, dialogs, sheets and menus get a black outline and no dimmed backdrop.
- **Motion**: `AbelBinding` reports `disableAnimations`, so every
  duration-based framework animation (dialogs, sheets, implicit animations)
  runs at 5 % of its length, about one frame; page routes use a builder with
  zero duration; `MediaQuery.disableAnimations` makes our own springs jump to
  their target; the notebook open/close transition is skipped. Indeterminate
  spinners and bars (`HwSpinner`, `HwProgressBar`) are still images.
- **Feedback**: presses show a solid grey block at once instead of a fade.
- **Scrolling**: no overscroll glow or stretch, clamping physics.
- **Canvas**: ruled, grid and dotted paper lines are drawn as an opaque grey
  at 60 % of their luma, on screen only (exports and recognition keep the
  stored colour). The laser trail is solid and disappears in one step instead
  of fading. Zoom and pan are unchanged.

## Detection

Auto asks Android for `Build.MANUFACTURER`, `BRAND` and `MODEL` over the
`abelnotes/device_info` channel and matches them in `eink_display.dart`,
the only vendor list. Every other platform is off.

| Entry | Confidence |
| --- | --- |
| onyx, boox | high: BOOX devices report ONYX |
| bigme, meebook, boyue, likebook | medium: vendor names as sold, not verified on a device |
| hisense `A5/A6/A7/A9…`, `Touch` | low: some units may report internal `HLTE…` model codes |
| pocketbook (not SURFpad) | low: most PocketBook readers are Linux, SURFpad is LCD |
| kobo, hanvon, ireader, mobiscribe, moaan, readmoo, `inkpalm`/`mooink` models | low |

A wrong or missing match is fixed by picking On or Off by hand.

Debug builds accept `--dart-define=ABELNOTES_FAKE_BUILD=MANUFACTURER|BRAND|MODEL`
to test Auto without the hardware.

## Out of scope

Low-latency pen drawing through a vendor SDK (for example Onyx's pen SDK) is
not used: those SDKs are closed source and cannot ship in an AGPL app. The
pen draws through Flutter's normal input path, with the panel's own refresh.
