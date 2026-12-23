# Security Policy

## Reporting a vulnerability

Please report security issues privately via [GitHub Security Advisories](../../security/advisories/new) — use the "Report a vulnerability" button on this repo's Security tab. Do not open a public issue for anything that could put users at risk before a fix ships.

This is a solo-maintained project: expect an initial response within a few days, not a guaranteed SLA. I'll credit reporters in the advisory unless you ask not to be named.

## Scope

In scope: the app's own code (this repository) — sync, storage, auth, credential handling, PDF/import parsing.

Out of scope: your own WebDAV/Nextcloud server's security, and third-party dependencies (report those upstream; see [ACKNOWLEDGMENTS.md](ACKNOWLEDGMENTS.md) for the dependency list).

## Known limitations

These are already known and intentionally not treated as new vulnerability reports — please check here before opening one.

**In transit** — WebDAV connections use TLS. On first connect, the certificate's SHA-256 fingerprint is pinned (trust-on-first-use); if it later changes without you re-authenticating, the connection fails instead of silently trusting it.

**Credentials at rest** — the WebDAV/Nextcloud password goes through `flutter_secure_storage`: Android Keystore (AES-256/GCM, hardware-backed where available), iOS/macOS Keychain (`WhenUnlocked`, not iCloud-synced), Windows DPAPI, Linux Secret Service (GNOME Keyring/KWallet). Server URL, username and the pinned fingerprint live in plain `SharedPreferences` — not secrets.

**Notebook content at rest: encrypted only if you turn it on.** End-to-end encryption is opt-in, per sync account (Settings → Sync), and off by default. While it is off, notes are plain JSON/ZIP, on-device and on your server: protect them the way you protect the rest of your self-hosted data (full-disk encryption, a trusted server).

With it on, files are encrypted on the device before upload (AES-256-GCM). The server still sees how many files there are, their sizes, when they change, and notebook ids. It can delete files or serve old copies. Readable originals uploaded earlier can remain in the server's trash and backups. PDFs shared with a public link stay readable by design. Losing both the passphrase and the recovery key makes the cloud copy unreadable for good.

The copy on the device is encrypted as well (XChaCha20-Poly1305, key in the OS keystore), except in the browser and on systems without a keyring; the settings say so there. It does not protect against someone using the unlocked device.

The design has not been audited by a third party. Details and limits: [`lib/core/e2e/README.md`](lib/core/e2e/README.md) and [`lib/core/vault/README.md`](lib/core/vault/README.md).

**Headless Linux with no Secret Service daemon** — `flutter_secure_storage` falls back to storing the credential in plaintext, and so does the key of an encrypted library. This is a known limitation of the platform/plugin, not silently hidden — see `lib/core/providers/auth_provider.dart` and `lib/core/e2e/e2e_controller.dart`. Both move to the keyring once there is one. Use full-disk encryption or a keyring provider if you run headless.

## Supported versions

Pre-1.0: only the latest release gets security fixes.
