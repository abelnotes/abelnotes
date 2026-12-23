# Encryption of the files on this device

When the library is end-to-end encrypted (`../e2e/README.md`), the copy this
device keeps is encrypted too. It follows the library on its own: on once the
library is unlocked here and fully encrypted, off when encryption is turned off.

## What it protects, and what it does not

It protects files read without the app's key: a stolen disk or SD card, a copy
of the data folder, another program that reads files but not the keyring.

It does not protect against someone who can use the unlocked device, or against
a program running as the same user on a desktop with an open keyring. Also:

- Still readable: notebook and page ids, colours, how many files there are, when
  each was last written, and roughly how big it is. Dates are kept by the file
  system, which records its own change time whatever an app sets; hiding them
  would take one container for everything, rewritten at every save.
- An imported file whose name is over about 135 bytes keeps its readable name
  (builds before 0.40.0; newer ones shorten it).
- The crash log is plain, and leaves notebook titles out.
- Rewriting a file does not erase the old blocks of an SSD. Only notes written
  after encryption was turned on are never on the disk in the clear.
- Files exported, shared or printed are ordinary files.
- On phones the picker, the camera and sharing pass files through the app's
  temporary folder: picked ones are deleted once read, the rest at the next
  launch (`TempCopies`).
- A build older than this one cannot read sealed files.

**Web**: a browser has no place for a key apart from the data itself, so the copy
in the browser is not encrypted and the settings say so. The same holds for a
Linux system without a keyring.

## File format

`ABLV`, version 1, a random 24-byte nonce, then segments of 1 MiB, each
XChaCha20-Poly1305 ciphertext and its 16-byte tag. The segment number is XORed
into the last 8 bytes of the nonce and the additional data byte says whether it
is the last, so segments cannot be swapped, dropped or added. There is always a
last segment, empty if need be. A file is not bound to its path: stores are
renamed as a whole. Readers take both forms, told apart by the first 5 bytes.

What is sealed is the content, zeros, and the true length in the last 8 bytes.
The zeros bring it to one of a few lengths (Padmé steps, at least 64 bytes): 3%
more on average, 12% at worst, and the exact size of an imported document does
not give it away.

Files named after what was imported (`assets/`, `sources/`) get a sealed name,
`N1-…`, the same construction as on the server (`E2eNames`) under a key derived
from this device's. `NamedFolder` is the only place that knows: callers use real
names, and find a file under either while the folder is being turned over. The
same names are sealed in `dirty_pages` and in the lists of pending deletes.

Text in the database (`title`, `remote_path`, and the text columns of
`page_text`) is the same thing in a blob; preferences hold it as `ablv1:` and
base64. SQL cannot search sealed text, so `SearchIndex` opens the rows itself, in
batches and in result order, until it has enough.

## Keys

- A random 32-byte key per device, in the system keyring only.
- `local-vault.json`, with a copy in the preferences: which key, the form wanted,
  whether all files have it, the key wrapped under the library key, and the
  library's key file. With these the passphrase or the recovery key opens this
  device when the keyring lost its entry.
- The key is read back from the keyring before the first file is sealed. It is
  never deleted or replaced: turning encryption off and on uses it again.

`VaultKeeper.start` runs before any store is opened. Sealed files and no key stop
the app at `VaultGate`: to the sync code an unreadable store looks like a missing
one, and the server's copy would replace edits never uploaded. For the same
reason `LocalVaultLockedException` must never be handled as a broken file.
`LocalVaultDamagedException` is one, and takes the usual recovery.

## Turning files over

`VaultKeeper.convert` walks the files in a background isolate, a few at a time
under the notebook's lock. Each is written beside the old one, flushed, read back
and compared, given the old date, and renamed only if the old one did not change
meanwhile. New saves already take the new form, so it can stop anywhere and goes
on at the next start. What fails (disk full) keeps its old form and is tried
again. Large files go segment by segment. The database is rewritten (`VACUUM`)
so that no readable text stays in its free pages.

Dates are kept to the second, which is all Dart can set; `SearchIndexer` takes a
file whose size changed by exactly the sealing as unchanged, or handwriting
would be recognised all over again.

## Cost

Desktop PC, 735 pages and 230 MB: opening 0.30 s plain, 0.50 s sealed; turning it
over 1.2 s. Saving a 77 kB page: 0.1 ms more. A 600 MB backup takes 50 MB of
memory.

A GPU (CUDA, OpenCL) would not help: files are small, the disk and the JSON take
most of the time, and the key would have to be copied to video memory.
