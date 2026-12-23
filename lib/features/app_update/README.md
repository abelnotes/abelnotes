# Updates

## Critical updates: "Update to continue"

A full-screen notice with one button, shown only when the store offers an
update marked critical. Normal updates never show it.

- **Who decides**: the store. On Google Play a release is critical when it was
  published with `inAppUpdatePriority` 5. Play counts every release between the
  installed and the latest one, so skipping the critical one does not avoid it.
  The app contacts no server of ours.
- **Where**: `UpdateGate` covers the home screen only. An open notebook sits on
  top of it, so writing is never interrupted: the notice is there when the user
  goes back. The library below stays mounted, so saves and sync finish.
- **Offline**: no answer means the app opens as usual. Nothing is remembered
  between launches, and the check runs again each time the app is resumed.
- **Other builds**: `UpdateSource.app` is null outside `ABEL_DIST=play` on
  Android. The FOSS build replaces `in_app_update` with a stub.

## Flatpak: a notice, never a block

`FlatpakUpdateNotice` shows a small card at the bottom of the library with "Later" and
"Update". The runner (`linux/runner/flatpak_update.cc`) asks the Flatpak portal,
which checks the repository the app was installed from about every 30 minutes
and only while the app is open. AbelNotes itself contacts nobody. The portal
cannot say whether an update is critical, so it never blocks. "Later" hides the
card until the next launch. The system may ask once for permission to let the
app update itself. `.deb` installs and other Linux packages show nothing.

## Web: reloads by itself

A new build is downloaded by the service worker while the old one keeps
running. `WebUpdateNotice` then reloads the page on its own, but only when
nothing can be lost or interrupted (`_idle`): library on screen with no dialog
or menu, no notebook open or still saving, no sync or encryption pass, every
local write in IndexedDB, nothing typed, copied or held in the pages tray, and
no touch for a few seconds. After a minute of waiting in the library it shows
the card with "Reload" instead. The page reloads by itself once per build (kept
in `sessionStorage`), so a broken deploy cannot loop. `web/index.html` looks for
a new build at launch, when the app comes back to the front and once an hour.

## Web: one tab at a time

Every tab keeps the index of the local files and SQLite's pages in memory, so
two tabs on one library would overwrite each other. `holdWebLibrary`
(`lib/core/platform/web_tab_web.dart`) takes a Web Lock before the store opens.
A tab without it shows `WebTabApp`: "Use it here" asks the other tab, over a
`BroadcastChannel`, to save, close the store and reload. A tab that does not
answer within 12 seconds (put to sleep by the browser) loses the lock and
reloads without storing anything. A tab holding notes the browser refused to
store keeps the lock and says so. Plain HTTP pages have no locks and no check.

## What's new, once after an update

`WhatsNewNotice` shows a card at the bottom of the library the first time a
version with something to tell runs over an older one. A new install is told
nothing. The card waits while an update card is out and is never in front of an
open notebook. Settings > About shows it again at any time. Builds that may link
to GitHub Sponsors (`kSponsorLink`, never the stores) add a quiet link to
Settings > Support; the library's own card then stays away for that session.

For a release that brings something users can see: set `WhatsNew.version`,
rewrite the `whatsNew*` sentences in every ARB file (four at most, what it does
and where it is) and list them in `WhatsNew.points`. A release with fixes only
leaves everything alone: who skipped a version still reads the last news.
