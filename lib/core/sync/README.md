# Sync: page merge and stroke deltas

## Traffic (measured 2026-11-19)

Tool: `test/sync_traffic_measure_test.dart`
(`ABELNOTES_MEASURE=1 flutter test test/sync_traffic_measure_test.dart`).
It writes 120 strokes on one page through the real save and push path
(`CanvasNotifier.save` → `SyncPush` → `SyncService.syncDelta`) against a
fake store that counts the uploaded bytes.

Strokes follow a local corpus of 1523 real pages: points per stroke p50 17,
p90 54, mean 26; pressure and absolute millisecond timestamps on 95% of
points; about 1.2 KB of compact JSON per stroke. Pages in that corpus: p50
0.7 KB (mostly empty), p90 455 KB, p99 1.2 MB, largest 2.6 MB (1679 strokes).

Writing pace: words of 2-6 strokes, 0.15-0.35 s between strokes of a word,
0.3-0.8 s between words, a 1.5-4 s pause every 5-8 words: about 80 strokes a
minute of steady note taking. The editor autosaves 1.2 s after the last edit,
at most 15 s after the first one, which gives one save every ~13 s here.

| page (after writing) | page file, JSON / binary | up per save | up per stroke | up per hour of writing | edit per stroke, JSON / binary | upload / edit |
|---|---|---|---|---|---|---|
| light, 160 strokes | 196 KB / 58 KB | 128 KB | 7.5 KB | 35 MB | 1.2 KB / 0.4 KB | 6x |
| medium, 520 strokes (corpus p90) | 617 KB / 185 KB | 559 KB | 33 KB | 154 MB | 1.1 KB / 0.3 KB | 29x |
| dense, 2120 strokes | 2.6 MB / 782 KB | 2.6 MB | 153 KB | 721 MB | 1.4 KB / 0.4 KB | 106x |
| PDF page (raster, 45-line text layer), 3 images, 420 strokes | 600 KB / 246 KB | 541 KB | 32 KB | 149 MB | 1.2 KB / 0.4 KB | 27x |

Every save uploads the whole page plus `document.json` (~0.2 KB) and
`metadata.json` (~0.3 KB): the page is over 99% of it. Each other device that
has the notebook open then downloads the same whole page once per save, so
the traffic repeats per device. Images and the PDF raster go up once; the PDF
text layer (25 KB median in the corpus) rides along with every save.

Conclusion: worth doing. On any page with real content a save costs 30 to 100
times the strokes it carries, and a dense page costs ~0.7 GB an hour of
writing, up and again down per device. Turning on the binary page codec alone
(`ABEL_BINARY_PAGES` at build time, read by releases since 0.37.11) cuts that
by 3.4x; stroke deltas cut it to the size of the edit.

### With stroke chunks on (measured 2026-11-19, same tool and pace)

The tool runs every page twice, flags off and on. Upload per save:

| page | flags off | chunks: first save of the session | chunks: later saves | chunks: close |
|---|---|---|---|---|
| light, 160 strokes | 128 KB | 66 KB | 7.8 KB | 196 KB |
| medium, 520 strokes | 559 KB | 495 KB | 7.6 KB | 618 KB |
| dense, 2120 strokes | 2.6 MB | 2.5 MB | 8.4 KB | 2.6 MB |
| PDF page, 420 strokes | 541 KB | 474 KB | 7.7 KB | 601 KB |

A later save is ~17 strokes in ~7 KB of chunk plus ~0.5 KB of
document.json and metadata.json: on the dense page 310 times less than
today, and another device pulling it downloads that chunk, not the page.
What is left is whole-page writes: the first save of a page in a session
when no seed matches (see "Seeded baselines"), the compaction every 64
chunks (~14 minutes of steady writing) and the one on close. An hour of
steady writing on the dense page: ~2.4 MB of chunks plus ~4 compactions
of 2.6 MB plus the close, about 16-19 MB instead of 721 MB (~40x); it was
~34 MB with the old limit of 24 chunks.

Re-measured 2026-11-25 with the limit at 64 and the readers gate open (same
tool): later saves 7.8 / 7.6 / 8.5 / 7.7 KB (light / medium / dense / PDF),
flags off 139 / 570 / 2635 / 552 KB. In the real app (Linux build, Docker
Nextcloud) one wavy stroke went up as a 1.05 KB chunk next to a 10-29 KB
page.

## Stroke deltas (Track S design)

A save uploads what changed on a page as a small immutable op chunk next to
the page instead of rewriting the page. Two flags: `StrokeOps.read` (list
and apply chunks) and `StrokeOps.write` (write them). With both off nothing
below runs and the sync is byte for byte what it was. Rollout is two
releases: 0.38.2 reads (writing off), the next one writes, per notebook and
only behind the readers gate below. See "Read on, write off" for what a
0.38.2 device does next to a writer.

### Files

```
_delta/<notebook>/pages/page_003.json            snapshot, as today
_delta/<notebook>/ops/page_003~k3f9a2x1~lz8q0c.abop   chunk: <page stem>~<device>~<clock>
```

- `ops/` is its own folder: old releases list `pages/` and take every
  `.json` there for a page, so a chunk must never sit in it or end in `.json`.
- device: 8 base-36 characters, drawn once per install and kept in
  prefs (`DeviceId`, `sync_device_id`; on the web the same prefs). It will
  also name the install in live collaboration. Chunks written before it
  carry a random tag per `SyncService`; nothing reads the tag but the
  ordering, so both kinds mix. With a stable tag a clock set back could
  name an existing chunk, so chunks go up create-only (`Overwrite: F`) and
  a 412 takes the next clock. A restored backup copying prefs to a second
  device shares the tag: chunks stay safe (create-only), but the future
  session id must not trust it alone.
- clock: hybrid Lamport, `max(last + 1, now in ms, highest clock seen in a
  listing + 1)`, base 36 in the name. Order of chunks is (clock, device).
- A chunk is written once with an atomic upload and never changed: a name
  identifies its content, so a listing is enough to know what a page holds.

Chunk bytes: `ABOP`, version byte `1`, varint length, UTF-8 JSON header, then
the elements of its add and replace ops as one page in the page codec
(binary form, JSON when a point is not finite), so elements are encoded
exactly like pages. Header:

```
{"pageId": "...",              // chunk applies only to the page with this id
 "ops": [["a","<id>"],["r","<id>"],["d","<id>"]],   // add, replace, delete
 "n": 2,                       // elements in the payload (a + r), checked
 "modifiedAt": "...",          // page modifiedAt after this edit
 "header": {...}}              // only when page fields other than content
                               // and modifiedAt changed (size, background,
                               // text layer): the page JSON without content
```

### Applying

A page = its snapshot, then its live chunks in (clock, device) order, ops in
the order they are listed:

- add: appended if the id is absent, ignored if present (a replay is a no-op).
- replace: swaps the element in place if present, ignored if absent: a
  delete wins over a concurrent move or recolor.
- delete: removes the id if present.
- header and modifiedAt: the later chunk wins.

Live chunks are those listed for the page, minus those whose `pageId` is not
the snapshot's (a file name reused after a delete) and those the snapshot
says it folded (`"foldedOps": [...]`, the first key of a snapshot written by
a compaction; old releases ignore the key). Two devices that drew on one
page offline produce two chunks of adds: both apply, no conflict.

### Versions and pull

The pull and push compare per-page version strings and never parse them.
With `read` on, a page with chunks gets the version
`<snapshot etag>|<device>~<clock>,...` (chunk ids sorted), a page without
chunks keeps the bare etag. So:

- `getRemotePageEtags` lists `pages/` and `ops/` (one more PROPFIND, only on
  the slow path and the safety net, as today) and reports those versions.
- The safety net first asks the version of the notebook's folder. Nextcloud
  moves it with any write, delete or rename below it, so the version of the
  last matching listing means nothing to list (believed for 30 minutes at
  most). Generic WebDAV and Drive have no such version and always list.
  The whole pull (changed pages, conflicts, 3-way merge, ghost and
  half-commit detection) runs unchanged on them.
- `downloadDeltaPage` downloads the snapshot (kept in memory by etag) and
  the chunks of the version it is asked for (immutable, kept by name), and
  applies them. The chunks are asked for together: one at a time, a page with
  40 of them took 2.9 s to open 60 ms from the server, now 0.85 s
  (measured 2026-12-24). A second device pulling a page after one save downloads one
  small chunk, not the page.
- `getPageVersions` (the push precheck) reports the same versions, so a
  chunk from another device makes the push pull first, as a page write does
  today.
- `downloadExplodedFull` applies chunks too.

### Push

`syncDelta` writes a chunk for a dirty page only when all of these hold,
otherwise it writes the whole page as today:

1. `write` is on and the notebook's readers gate is open (below).
2. The caller passed the page's sync baseline (`lastSyncedPages`), and
   that object is the one this `SyncService` itself last downloaded or
   uploaded for the page, at the version the caller passes as base, or a
   seeded baseline (below). After a restart the baseline of an unpushed page
   is the server's version kept beside the store (`bases/`, written after the
   page, dropped when the page goes up): it qualifies as a seeded one, and a
   three-way merge against it keeps offline erases. When it is missing the
   baseline is the emptied page, which never qualifies: deletes made offline
   would be lost from a diff against it, and a merge keeps both sides.
3. The diff baseline to page is expressible: applying it to the baseline
   gives back exactly the page's elements and fields. List order is not
   kept (painting sorts by zIndex), so a merge that interleaved the two
   sides still goes as a chunk. Duplicate ids, or another page id, write
   the page.
4. The page has fewer than 64 live chunks, and on a page over 32 KB its
   chunks stay smaller than the snapshot; else this save compacts.

After the uploads, in one round trip with the check that document.json is
unchanged, the snapshot of each chunk must still exist: a page deleted on
another device meanwhile drops the chunk and raises
`RemotePagesChangedException`, so the pull shows the deletion conflict as
it does today. document.json and metadata.json then go up as today:
metadata stays the commit marker that wakes the other devices.

A page file that is missing while document.json still names it is not a
deletion: the server lost it, or the new list has not landed yet. A pull keeps
the page and the next save offers it again.

### Compaction

A whole-page write while chunks are live is a compaction: the snapshot is
the materialized page plus `"foldedOps"` naming the chunks of the base
version, written with If-Match on the snapshot part of that version. On
success the folded chunks are deleted, best effort: a chunk that survives is
skipped by readers because the snapshot names it, and deleted by the next
compaction. Two devices compacting at once: one If-Match fails (412), that
device gets `RemotePagesChangedException`, pulls, merges and pushes again,
as for any page written on two devices today. Its chunks are never deleted
by the loser, and the winner deletes only what it folded, so a chunk written
during a compaction stays live on top of the new snapshot.

### Old releases and mixed fleets

Old releases read snapshots only. While a device writes chunks, an old one
sees its strokes at the next compaction: after 64 chunks on a page, when
the notebook is closed (`closeNotebook` writes every page whose version has
chunks whole before it lets go), when the app goes to the background with
8 or more chunks on a page, and when the writer learns that the readers
gate closed. An old release writing a page over a snapshot keeps the chunks
live on top of its write: its adds and deletes stand, chunk adds stay
(union), and a chunk replace of an element it also changed wins over its
change. The readers gate keeps writers off chunks while such a device is
around.

### Readers gate

A device on 0.38.1 or older reads only snapshots, and a 0.38.2 device reads
chunks but cannot say so: neither writes anything a newer release could
look for. What they all do is rewrite `document.json` from their model on
every save, which drops any key they do not know. That is the signal:

- Writers (this release, `read` and `write` on) write
  `"opsReadersSince": <ms>` into `document.json`: the value they found
  there, or now when it was missing (or in the future).
- Chunks are written for a notebook only when the `document.json` the push
  replaces carries the key and it is at least `StrokeOps.readersHold`
  (14 days) old: no device without chunk writes saved the notebook for two
  weeks. Else every save writes whole pages, as before.
- Any save by an older release (or with `write` off) drops the key: the
  next writer save restarts the 14 days from then.
- When a writer learns the gate closed (a pull or a push read a
  `document.json` without the key, or with a fresh one) it writes every
  page with live chunks whole at its next save, and the pull loop starts
  that save at once (`CanvasNotifier.compactIfGateClosed`).

Why `document.json`: it goes up on every save of every release since the
delta folder exists, it is read on every pull that sees a change, and its
upload is conditional (If-Match on the version this device merged), so a
writer cannot put the key back over an old release's write without having
pulled it first. A per-device file was the other option, but old releases
write none, so it could never name them.

The gate value a push uses is the one of the version it replaces: cached
from the last pull or push of that `document.json` version, else read with
one GET (first push of a session, servers without If-Match). A cache that
is stale lets one round of chunks go up before the document If-Match fails;
the pull then sees the gate closed and the retry folds them.

What the gate cannot see: an old release that only reads a notebook (opens
it, never saves) for 14 days and then keeps reading while a writer is
active. It sees the page as of the writer's last compaction (close,
background, 64 chunks), never a loss: its first save closes the gate, and
the union rule above keeps every chunk stroke. A device clock far in the
past could also write an old `since` when it restarts the hold; the hold
then ends early on the others.

### Seeded baselines

A page's first save in a session used to be a whole-page write: no
baseline this `SyncService` read or wrote. Now each page this service
writes (chunk or snapshot) gets a fingerprint of what the server holds at
that version: the number of elements, an order-free sum of a 48-bit
sha256 prefix of each element's compact JSON, and a hash of the page
fields (`pageFingerprint`, cached per element, so a save costs only its new
elements). The fingerprints go into the pull baseline file next to the
page versions (`"ops": {"page_001.json": ["<version>", "<print>"]}`), and
only while the stored page version is the one printed.

At the next open they are offered as seeds; a save uses one only when the
page version it pushes over is the printed one and the editor's baseline
page (read from disk) has the same fingerprint, i.e. it is exactly what the
server held there. An offline edit, a pull that moved the page, a page
rebuilt after a restart: different print or version, whole-page write as
before. The same check runs within a session when the editor's baseline is
not the object this service wrote (a notebook reopened without a restart).
Older builds rewrite the baseline file without the `ops` key: no seeds,
never a wrong one.

### Read on, write off

What a device of the reading release does, next to a writer and alone:

- It lists `ops/` with `pages/` (and in the push precheck) and reads
  pages as snapshot plus chunks, so it pulls and merges a writer's strokes
  like any other change. A missing `ops/` is no chunks: on a folder no
  writer touched, the versions are the bare etags and the page bytes it
  writes are the ones the release before wrote (no `foldedOps` key without
  chunks).
- It never writes a chunk and never creates `ops/`: `_chunkFor` and the
  compaction requests (chunk limit, the size rule, close) need `write`.
- Its saves drop the readers mark from `document.json`, so writers next to
  it go back to page writes (see "Readers gate").
- When it saves a page whose base version has chunks, its page write is a
  compaction: the snapshot holds the materialized page, names the chunks
  of its base in `foldedOps`, goes up with If-Match on the snapshot part of
  that base, and the folded chunks are deleted after it landed. This is
  not optional. Without `foldedOps` the chunks stay live on top of its
  write and replay: an element it erased comes back, a stroke it moved
  jumps back (the old-release case above). The race with a writer is the
  one of two compactions: a writer's compaction in between fails the
  If-Match, so the reader pulls, merges and pushes again; a chunk written
  in between is not in its base, so it is not folded or deleted and stays
  live on top of the new snapshot.
- It does not sweep orphan chunks (chunks of a page the `pages/` listing
  lacks). Readers have no use for it, since only writers make chunks, and
  a page replaced by an atomic upload can be briefly missing from a
  listing (a WebDAV MOVE with Overwrite may delete the target first).
  Writers sweep, and only pages missing from two listings in a row.

Tests: `test/stroke_ops_devices_test.dart` ("read on, write off"),
`test/stroke_ops_sync_test.dart` and `test/stroke_ops_gate_test.dart`.

### Deletes, undo, conflicts

- Deleting a page deletes its chunks too (best effort); leftovers never
  apply to a new page with the same file name (pageId check).
- Undo needs nothing: an undone erase is an add of the same id after the
  delete; an undone move is a replace. See "Undo" below.
- Conflicts and their UI are untouched: they come from the 3-way merge on
  materialized pages, exactly as with page writes.
- Drive: same files through `RemoteStore`; nothing backend-specific.

### Failure cases

| failure | effect |
|---|---|
| crash after the chunk upload, before metadata.json | chunk is live; the next listing shows a new version, other devices pull it at the next safety-net PROPFIND; this device's restart has no baseline, so it writes the page (compaction) after the precheck pulled the chunk in |
| chunk upload cut off | atomic upload: the file is whole or absent |
| damaged chunk | `FormatException` like a damaged page: the pull's corruption path; the next whole-page write folds it |
| chunk deletes after compaction fail | skipped by `foldedOps`, deleted by the next compaction |
| two compactions at once | If-Match: one wins, the other merges and retries |
| page deleted while a chunk goes up | snapshot check after upload: chunk removed, deletion conflict as today |
| old release rewrites a snapshot with folded chunks still listed (crash between compaction and chunk delete) | `foldedOps` lost, those chunks replay: a replace can undo that release's later change to the same element, an add can bring back an element it erased; no ink is lost, and the next compaction ends it |
| clock skew between devices | only orders concurrent replaces of one element; ties broken by device |
| listing of `ops/` fails | the pull fails as for `pages/` (never read as "no chunks" unless 404) |

### Orphan sweep

Writers delete chunks of a page the `pages/` listing lacks (a page deleted
by a release without chunks) once they are an hour old and the page was
missing from the previous listing of this service too: a page replaced by an
atomic upload can be briefly missing from one listing (a WebDAV MOVE with
Overwrite may delete the target first).

### Limits (chosen 2026-11-25)

- `maxLiveChunks` 64 (was 24): at the measured pace a compaction every
  ~14 minutes of steady writing instead of ~5. A fresh reader of a page
  downloads at most 64 small files; the size rule still compacts pages
  under 32 KB as soon as their chunks outgrow them.
- `pauseCompactFrom` 8: going to the background compacts only pages with
  8 or more chunks, so switching apps after a few strokes does not upload a
  dense page whole.

## Undo

Undo used to put back a snapshot of the whole page, so undoing a step after
a pull merge wiped what the other device had added. Each `UndoEntry` now
keeps the page before and after its step and undo applies the difference
as element operations on the live page (`revertStep`,
lib/core/sync/undo_ops.dart), by element id:

- added by the step: removed if still as the step left it.
- removed by the step (erase, delete, cut): put back if absent, after the
  element that preceded it.
- changed by the step (move, transform, recolor, recognize): set back if
  still as the step left it.
- page fields (size, paper, PDF text layer): set back only where the page
  still has the step's value; asset references as a set difference.

"Still as the step left it" compares up to the page codecs' rounding
(`sameOnTheWire`, 0.01 on every number): a pull hands back this device's
own stroke decoded from the server, and exact equality read it as changed
elsewhere, so undo left it in place (seen in the real app).

The rule: an element or field changed or deleted elsewhere since the step
is left alone (the newer edit wins, nothing deleted elsewhere comes back).
The step is still consumed. Redo is the same operation the other way.

A step's end is sealed lazily at the next boundary: the next step on the
page (it ends where that one begins), undo, redo, and before every merge
(`_sealForMerge`). A gesture whose follow-ups go on after a merge (drag,
eraser burst, width slider) grows a second segment from the merged page,
so its undo takes back both parts and not the merge. Without a merge, undo
and redo return the exact page objects, as before. Grouped steps (paper on
all pages) still undo together. Undo marks the notebook dirty and yields a
new page object, so the save diffs it and a chunk carries the ops.

Tests: `test/undo_ops_test.dart`, `test/undo_history_test.dart`.

## Pull baselines

The meta ETag and the page ETags a device last saw decide what a pull
downloads: an unknown page is fetched. They used to live only in
shared_preferences, which are per install, while the notebooks folder is not:
a native build and the flatpak on one PC both use `~/Documents/AbelNotes`, so
the second one downloaded every page of a notebook the first had synced
(735 pages, ~3.5 min).

`SyncBaselines` (lib/core/services/sync_baselines.dart) keeps them in the
store folder too, `notebooks/<id>/.sync_baseline.json`:

```json
{"v": 1, "backends": {"<key>": {"meta": "…", "pages": {"page_001.json": "…"}, "at": 1732190000000}}}
```

- Key: sha256 (first 32 hex) of what `RemoteStore.baselineIdentity` names:
  WebDAV = DAV URL (scheme and host lowercased, user included) + remote root;
  Drive = id of the root folder, unique per account and folder. A baseline
  read on another server would keep stale pages, so an entry is only ever
  used by the server that wrote it. At most 4 entries, oldest dropped.
- It describes what is on this disk, so it is written where the prefs were,
  after the local write; writes are tmp + rename under a per-file lock.
  Missing, corrupt or another `v`: no baseline, the pull fetches every page
  (as on a fresh install). The store folder is never created for it, so a
  library stub stays a stub.
- Read order: the file's entry, else this install's prefs, which are then
  copied into the file. Prefs are still written: older builds after a
  downgrade read them, and they are the fallback when the key is unknown
  (Drive offline at open, no remote).
- Never leaves the device: `assembleZipFromLooseStore` lists the files it
  packs, snapshots skip it, an archive entry with this name is ignored when a
  package is exploded (no planting through an import), and a rebuild of the
  store (rename, cover, restore) carries it over as prefs did. Search,
  folder sync and library scanning only read named files.
- Forgetting: a disconnect or backend switch drops the entry of the remote
  being left in every notebook (all entries when it can't be named); entries
  of other servers belong to other installs on the same folder. Per-notebook
  forgets (deleted elsewhere, rebuild on the server) drop the current
  server's entry; the settings "re-download" drops the whole file.
- Not moved: pending deletes, the pending metadata commit and the unpushed
  merge base. They are this install's queued work, paired with its own
  retry state, and two installs replaying them is not obviously safe.
- Web: same code over the IndexedDB-backed file layer (`io_web.dart`).
- Windows: `File.rename` replaces an existing target (documented for every
  platform), but fails while another process holds it open (a second
  install, an indexer, a sync client). The write then deletes the target and
  renames again: a crash in between leaves no file, i.e. a full pull.
- The editor's first pull waits for the baseline to load
  (`SyncSession.baselineLoad`); before, a fast server could win that race
  and diff against an empty map. The push waits for it too: a save right
  after open otherwise found no page version, skipped the "server moved"
  check and went up without If-Match, replacing what another device had
  pushed while this one was closed. Waiting holds nothing back: the edit
  stays dirty and goes up after the merge, as any other moved-server push.
- A device that knows no version at all of a notebook (no page version,
  no meta ETag, no document version: it never synced it, or lost its
  baseline) pushes create-only: pages through an atomic upload whose MOVE
  carries `Overwrite: F`, `document.json` with `If-None-Match: *` (Drive
  checks just before the write). A 412 means the server already holds
  that file: `RemotePagesChangedException`, pull, merge, push again with
  If-Match. That first pull merges each local page with an empty base
  (union, a same-id clash is a conflict prompt) instead of replacing it,
  since the local copy is not the server's past. The cost is that a
  stroke erased on the server can come back from an old local copy;
  nothing drawn on either side is lost. Test:
  `test/sync_fresh_device_push_test.dart`.

## Many files in one request

On Nextcloud most of a small file's time is the request itself, not its
bytes. `WebDavBatch` (`lib/core/services/webdav_batch.dart`) joins small calls
made at the same moment, below the rest of the engine:

- Uploads up to 1 MB go to `remote.php/dav/bulk`, the desktop client's own
  channel. The server checks each file's MD5, which replaces the size check.
  It has no precondition, so a guarded write sends only its temporary file
  that way; the rename that carries the `If` stays one request per file.
- `.json` downloads of one folder come as a zip of the chosen files
  (Nextcloud 31), refused if a CRC is wrong.
- A file with nobody to join, a server without the feature (asked once, from
  its capabilities), a refused file or a failed batch: one request per file,
  at most six at a time. Two failures in a row stop batching for ten minutes.

Callers with much to move ask `parallelCallsFor` how many calls to keep open.
280 files of a real notebook on a test server: 200 pages down in 2.2 s
instead of 11.9, encrypting 33 s instead of 50, guarded saves 54 s instead
of 68 (the renames are what is left).
