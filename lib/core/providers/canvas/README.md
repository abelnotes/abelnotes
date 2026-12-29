# The open notebook

`CanvasNotifier` holds the editor state and the edits. Saving and syncing live
in their own classes, which see it only as `CanvasCore`:

| Class | Does |
|---|---|
| `SaveFlow` | a save from start to end, and draining all of it on close |
| `NotebookSave` | writes to the local store |
| `SyncPush` / `SyncPull` | upload and download |
| `PullLoop` | when to ask the server for changes |
| `RemoteMerge` | takes a pull into the notebook, conflicts included |
| `DiskPages` | the pages kept on disk (below) |
| `OrphanAssets`, `PageListRepair`, `PageEncoder` | unused assets, pages the list forgot, page JSON |
| `SyncSession`, `SyncRecords`, `SyncStatus` | what this session knows of the server, what is remembered on disk, what the pill shows |

`sync_api.dart` is the only door for the screens.

# Page residency

A notebook can have thousands of pages; an iPad browser tab dies long before
they all fit in memory. So the editor keeps only some pages in memory and the
rest in the local store.

## What is in memory
- The current page, `PageResidency.radius` (3) pages on each side, and every
  page with unsaved edits. Soft cap `maxResident` (24) pages / `maxPoints`.
- `document.pages` is the list of pages; `state.pages` holds only the resident
  ones; `pagesOnDisk` the ones in the store. A page missing from `state.pages`
  is NOT deleted unless `document.pages` drops it.
- A clean page leaves memory only when it matches both baselines (stored and
  last synced), so nothing unsaved is ever dropped.

## Who reads pages on disk
Find, thumbnails, export, asset cleanup and sync read pages from
the store one batch at a time (`DiskPages`: `forEachPage`, `findStubs`,
`thumbs`, `assetRefs`) and never make them resident.

## Read-only copies
A preview has an id of its own, so pages and assets are read from
`CanvasCore.storeId`, never from the open notebook's id:
- a notebook another window has open (`showMirror`): that notebook's folder.
  When the other window saves, `DiskPages.refreshMirror` reads the page list
  and only the pages whose file changed; zoom and position stay.
- a file opened from outside: no folder (null), so every page stays in memory.

## Pull and first download
- A pull that changes a page kept on disk writes it straight to the store; its
  ETag is recorded only after the write lands (compaction uploads store
  copies). A page that became resident meanwhile is replaced only when clean.
- The first download streams pages and assets into a side folder
  (`FileService.beginStoreBuild`) that replaces the store only when every page
  arrived; the notebook then opens with `openStoreWindowed`.

## Web
`io_web.dart` keeps only the file index and small files in memory; pages,
assets and packages are read from IndexedDB (48 MB LRU). Reads of those on
the web must use the async file API.

## Checking it
`test/page_residency_*_test.dart`, `test/read_only_copy_test.dart`, and the dev scenarios (`lib/dev/scenario`,
`ABEL_SCENARIO=big_open`, `reload`) on a real web or Android build. Measured
2026-12-19 with 1490 pages: web (400 MB heap) open 0.6 s, page turn p95 17 ms,
jump p95 35 ms; Android emulator open 39 ms, ~260 MB.
`ABEL_PAGE_RESIDENCY=false` builds the old all-in-memory editor to compare.
