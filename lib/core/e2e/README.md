# End-to-end encryption of the library

Opt-in, per sync account. When it is on, every byte AbelNotes writes to the
cloud (Nextcloud, any WebDAV server, Google Drive) is encrypted on the device
before upload and decrypted after download. The server keeps doing what it
does today (store files, report versions, refuse a stale If-Match) but can no
longer read notes, titles, folders, pictures or PDFs.

The files a device keeps are encrypted separately, with a key of its own:
[`../vault/README.md`](../vault/README.md).

## What the server still sees

- How many files there are, their sizes (rounded only by the segment
  overhead), when they change and the folder layout of the sync tree.
- Opaque names: with encryption on, a notebook's remote name is its id
  (`<id>.abelnote`, inside `<base>/.e2e/`), never its title. Folder names live inside
  `folders.json`, which is encrypted.
- Pictures and PDF pages under encrypted names (see "File names"), so only
  how long a name is. Pages, stroke chunks and PDF sources are called by
  number or id.
- That the library is encrypted (`.abelnotes-keys` sits next to it).

It cannot read or forge content: every file is authenticated. It can still
delete files, keep serving an old copy of a file (rollback) or swap two whole
encrypted files of the same library. Rollback and deletion are outside what
encryption can prevent; the swap is accepted for now (see "Not done yet").

- What it already had: a delete over WebDAV goes to the server's trash, so
  the readable originals stay there (Nextcloud: 30 days by default) and in
  the server's own backups. The app says so when the pass ends and leaves
  emptying it to the user. Google Drive deletes for good.
- PDFs shared with a public link (`<base>/shared/`): readable by design, and
  moving one would break its link. The share dialog says so, and revoking the
  last link deletes the PDF.

## Design

### Layer

`EncryptedRemoteStore` wraps the real `RemoteStore` (WebDAV or Drive):
`uploadFile*` encrypt, `downloadFile` decrypts, `getContentLength` reports
the plaintext length, everything else passes through. The sync engine, its
conflict handling, If-Match, atomic uploads, stroke chunks and folder sync
do not change: they see plaintext and versions, as today. Ciphertext
versions are what the server reports, so change detection keeps working.

### Keys

- **Library key**: 32 random bytes, made once when encryption is turned on.
  Every file key is derived from it.
- **Key file** `<base>/.abelnotes-keys` (JSON, plaintext): format version,
  key id (8 random bytes, hex), the library key wrapped twice with
  AES-256-GCM: once under the passphrase key, once under the recovery key,
  plus a key check. Nothing in it helps without the passphrase or the
  recovery key.
- **Passphrase key**: PBKDF2-HMAC-SHA256, 600 000 iterations (OWASP 2023),
  16-byte salt; parameters stored in the key file so they can be raised
  later. Chosen over Argon2id because one KDF must run everywhere the key
  file is opened, and the browser has PBKDF2 natively (WebCrypto) while
  Argon2 there would be a slow pure-Dart loop.
- **Recovery key**: 32 random bytes shown once as 52 Crockford base32
  characters in groups of 4 (also offered as a file to save). High entropy,
  so HKDF-SHA256 is enough, no slow KDF.
- **On each device** the unwrapped library key is kept in the platform
  secure storage (`flutter_secure_storage`), next to the sync credentials.
  Where there is no keyring (headless Linux) both are kept in the app's
  preferences, readable, and move to the keyring once there is one.
  On the web that storage is the same one that already holds the WebDAV
  password or Drive session.
- Changing the passphrase rewraps the library key only: no file is
  re-encrypted. A lost passphrase AND recovery key means the cloud copy is
  unreadable; devices that still hold the key keep working and can set a
  new passphrase.

### What the server cannot order

The key file is plain JSON that the server can rewrite, so nothing in it
that would put notes in the clear is taken on trust:

- `state` is signed with the library key (`state_mac`). An unsigned
  `disabling` counts as `on`: no device decrypts the library for it.
- Turning encryption off leaves `.abelnotes-keys-off` in place of the key
  file: a proof only the library key gives. Devices without the key check it
  against `off_hash`, seen in the key file the first time.
- A key file that vanishes is put back while `.e2e/` still has files. With
  the library gone too and no valid proof the device locks, says so, and
  syncs in the clear only if the user tells it to.
- Once a device has seen a library fully encrypted, a plain file never wins
  over a sealed one, even if the state says `migrating` again.

While encryption is off every write goes through `PlainStoreGuard`: it looks
for a key file first (at most every 15 s), so a device that has not noticed
encryption coming on stops instead of uploading readable files. Within those
15 s a file can still go up readable; the pass, or the next look for strays,
seals it. Servers that answer 403 for any dotfile are asked for the folder
listing instead.

Not covered: a device new to the account, which has never seen the key file
and to which the server does not show it.

### File format (`ABNE` v1)

```
magic "ABNE" | version 1 | key id (8) | file salt (16) | segment log2 (1)
segment 0: AES-256-GCM ciphertext of 64 KiB plaintext | tag (16)
...
last segment: 0..64 KiB plaintext | tag (16)   (always present, may be empty)
```

- File key = HKDF-SHA256(library key, salt = file salt, info = "abelnotes
  file v1"). A fresh salt per upload means a fresh key per upload, so the
  segment nonce can be the segment index (12 bytes, big endian) without
  ever repeating a (key, nonce) pair.
- AAD of each segment = header bytes | segment index | last-segment flag:
  a cut, a reorder or a truncated file fails to decrypt instead of
  decrypting short.
- Version 2 is the same file with a zlib-compressed payload: JSON, when it
  makes it at least 10% smaller.
- Version 3 is version 2 holding a page in the binary form
  (`ABELNOTE_FORMAT_GUIDE.md`); opening it gives the page's JSON back. Written
  only when that JSON comes back byte for byte, and not by the web app (the
  work would block its only thread; it reads them). Pages shrink to about an
  eighth, against a quarter for version 2. Pictures, PDFs and archives stay version 1 (already compressed,
  and the sync engine checks their sizes). The length of a compressed file
  says nothing about what is inside, so listings report no size for JSON.
- Overhead: 30 bytes + 16 per 64 KiB. Plain length is computable from the
  ciphertext length, which keeps the engine's post-upload size checks.
- AES-GCM because the browser has it natively (WebCrypto).

### File names

Files in `_delta/<id>/assets/` carry the name of what was imported
(`<uuid>_lab report.pdf_p1.png`). `E2eNames` encrypts each one into
`N1-<base64url(tag | text)>`:

- Two keys derived from the library key with HMAC-SHA256. Tag = first 16
  bytes of HMAC(tag key, name); text = name XOR HMAC(stream key, tag | block).
  Deterministic (the SIV construction), so every device computes the same
  name and nothing has to be looked up. A leading UUID is packed to 16 bytes.
- Names start with a random UUID, so equal results say nothing new.
- The result must stay within 230 bytes. New assets keep at most 120 bytes of
  the file's own name (`newAssetKey`); an older one too long for that keeps
  its readable name rather than failing to sync.
- A readable name found in an encrypted library (test builds before 0.40.0)
  is renamed when its folder is listed, and still found by a download.

### Failure safety (the rule that matters most)

A file that does not decrypt is never "absent", "corrupt, delete it" or
"empty". `EncryptedRemoteStore` throws `E2eLockedException` (no key on this
device) or `E2eDecryptException` (wrong key, tampered, truncated), both
`RemoteStoreException`s with status 423 that the engine treats like a
server error: it stops that pass, deletes nothing, uploads nothing over it,
and the library shows why.

A device that finds `.abelnotes-keys` but has no key does not sync at all
until it is unlocked: it shows "This library is encrypted, enter the
passphrase or the recovery key".

### Where the encrypted library lives

In `<base>/.e2e/`, next to the key file `<base>/.abelnotes-keys`. The app
keeps addressing `<base>/...`; `EncryptedRemoteStore` maps every path into
`.e2e/` and listings back. Same shared folder, so a Nextcloud share or a
Drive folder keeps working.

### Old builds

Builds before encryption (0.39.0 and older) take a page they cannot parse
for a page the server truncated, and "repair" it by uploading their local
copy: in the same folder they would overwrite sealed pages with older
plaintext, even after months switched off. They never look inside `.e2e/`,
and once the plaintext library is removed they see an empty library: at
worst they drop their own synced local copies (safe on the server and on
the other devices); unsynced edits stay behind the "deleted on another
device" notice. They cannot touch the encrypted library.

### Turning it on

1. Settings > Sync > End-to-end encryption: explains what changes, asks to
   update AbelNotes on every device first, sets the passphrase, shows the
   recovery key and asks its last 4 characters back. Nothing reaches the
   server before that.
2. Writes `.abelnotes-keys` with `"state": "migrating"`. Every device with
   encryption support stops syncing while the state is not `on`, so none
   takes a half-copied library for deletions.
3. Copies every file of the plaintext library into `.e2e/`, sealed,
   titled roots as `<id>.abelnote`, six at a time within a byte budget. One
   read and one create-only write per file: nobody reads the copies yet, so
   one listing at the end finds any upload cut short. A pass can stop anywhere (app closed, offline): it tries again by
   itself while the app runs, and at the next start.
4. Lists the plaintext library again and redoes what changed since its copy
   (an older build keeps syncing there), until a look finds nothing new. A
   copy left by an earlier pass counts only if it is clearly younger than its
   original; otherwise the two are compared by content.
5. Sets `"state": "on"`, then removes the plaintext library (all but the key
   file, `.e2e/` and `shared/`). What a removal cut short leaves behind is taken in like
   any file an older build adds there: a sealed copy always wins over it.

Notebooks stay usable meanwhile: edits are saved on the device and synced
when the pass ends. An older build that writes in the seconds between the
last look and the removal is still missed.

A copy goes up without a condition only within seconds of reading its
original. After a sleep or a dropped connection it is create-only: another
device may have finished the pass and be writing newer pages there.

Turning it off first takes in any plain file still beside `.e2e/` (it would
pass for a page already copied out), then is the same copy back out (state
`disabling`); `.e2e/` and the key file go last. Roots keep their id names.

A notebook whose server name still has its title (a device that knew it from
before encryption) is sent, found and deleted under its id; a titled root
already in `.e2e/` is renamed when the library is listed.

### Devices already running

Every library sync and editor pull starts with a recheck of the key file
(a version probe when it is known, at most every 15 s): a device notices
encryption turned on (locked, paused while `migrating`, then asks to
unlock) or off (back to plain, see "What the server cannot order") without a
restart. Nothing a listing misses is taken for a deletion when:

- a plain listing holds `.abelnotes-keys` (the pass stops and rechecks);
- the key file moved since the pass began (forced recheck before any
  notebook is trashed or marked "deleted on another device");
- `.e2e/` is missing while this device thinks it is on (the listing fails
  instead of reading as an empty library, and `.e2e/` is not recreated).

A plaintext file found inside `.e2e/` (nothing writes one there) is refused
and sealed in place.

## Platforms

Same code everywhere (`package:cryptography`): WebCrypto on the web,
pure Dart elsewhere, plus `cryptography_flutter` where it gives native
AES-GCM (Android, iOS, macOS) if the measured speed asks for it. Target:
a 2.6 MB page in under 50 ms, a 50 MB PDF in under 2 s on a mid phone.

## Not done yet

- Path binding: the AAD does not include the file's path, so the server can
  swap two encrypted files of the same library (the app would then show
  one page's content as another's). Binding needs a stable logical name per
  file, which atomic uploads and notebook renames don't keep today.
- Sharing an encrypted notebook with someone else's library.
- OCR sidecars and any future remote file go through the same store and are
  covered automatically.
