# Proton Authenticator for Omarchy

> **Version 2.0.1 requires Omarchy 4.6+.** For older
> Omarchy versions, use the signed [v1.2.2 release](https://github.com/mapski/omarchy.proton.auth.git-plugin/releases/tag/v1.2.2)
> and run `./install.sh` from the verified tag checkout for a non-Git
> installation. A detached checkout alone does not prevent Omarchy's updater
> from fast-forwarding to the upstream branch. The installer leaves an
> existing Git-managed installation alone. Use `./install.sh --force` from
> that v1.2.2 checkout only if you intend to replace an existing Git-managed
> install with the pinned file-copy install. The installer backs up the previous folder.

Copy 2FA codes from the Omarchy bar without showing them. Keep the official
Proton Authenticator app for sign-in, account management, and sync. The
plugin reads its local vault without a native build step or background daemon.

Independent community plugin by mapski. Not affiliated with or endorsed by
Proton AG. Review screenshots use public synthetic accounts only. No real account or code is shown.

![Compact Frosted panel after copying a demo code, with every code still masked](docs/preview-2.0.0-compact.png)

This Compact Frosted preview shows three synthetic accounts after a copy. No OTP
digits reach the panel unless you explicitly choose Reveal.

## Install and update

```sh
omarchy plugin add https://github.com/mapski/omarchy.proton.auth.git-plugin.git --enable
omarchy pkg add python-cryptography libsecret wl-clipboard
omarchy pkg aur add proton-authenticator-bin
```

Package installation may require administrative approval. The plugin itself
runs as your user. Open the official app once and set up its keyring-backed
vault. Password-backed and insecure fallback key storage are not supported.

```sh
omarchy plugin update io.github.mapski.proton-authenticator
```

No compiler or post-update build is needed. These commands install mutable
upstream HEAD, which may differ from a release or verified snapshot. After an
update, run `omarchy restart shell` to start the installed service code afresh;
the supported restart refuses to interrupt an active session lock.
Marketplace verification tracks an exact commit separately from the GitHub
release. Follow the [update verification request](https://github.com/omacom/omarchy-plugin-marketplace/issues/16190)
and check the exact verified snapshot on the
[marketplace listing](https://plugins.omarchy.org/plugin.html?id=io.github.mapski.proton-authenticator).

Requirements for 2.x: Omarchy **4.6 or newer** with the Quattro plugin API, the official desktop app,
Secret Service (`libsecret`, normally gnome-keyring), system Python 3 with
`cryptography`, and `wl-clipboard` with `--sensitive` support (2.3 or newer).
The helper uses `/usr/bin/python3 -E -s`: user-site packages and Python environment
overrides do not replace its dependencies. `pyotp` is no longer required.
The standard-library HMAC implementation is covered by literal RFC 4226/6238
vectors and Steam fixtures.

If the vault is empty or hasn’t been set up, the panel offers **Open Proton**,
**Setup help**, or **Retry** as appropriate. **Unlock and retry** explicitly
allows the system keyring to prompt. Regular **Retry** does not. The panel
never asks for Proton credentials or installs packages.

## Usage

Click the bar icon, or run:

```sh
omarchy-shell shell summon io.github.mapski.proton-authenticator '{}'
```

For a hotkey, first check that it is free in Omarchy’s keybinding menu. An
optional user binding in `~/.config/hypr/bindings.lua` is:

```lua
o.bind("SUPER + ALT + A", "Proton Authenticator", "omarchy-shell shell toggle io.github.mapski.proton-authenticator")
```

The plugin does not replace existing keybindings automatically.

| Action | Control |
|---|---|
| Search | Start typing; search is focused on open, with fuzzy issuer/account matching |
| Select | Arrow keys or Ctrl+J/K without revealing a code |
| Copy without revealing | Enter or click a row |
| Move five rows | PgUp / PgDn |
| Pin or unpin | Ctrl+P or right-click a row; a star marks a pin |
| Reveal one code | Ctrl+Shift+R or Reveal in the header |
| Hide a revealed code | Ctrl+H or Hide in the header |
| Clear search / close | Esc clears a nonempty search; another Esc closes |
| Focus controls | Tab / Shift+Tab |
| Next / previous bar panel | Ctrl+Tab / Ctrl+Shift+Tab |
| Add, edit or sync | + Add opens the official app |
| Refresh | ↻ in the header, Ctrl+R, or right-click the bar icon |
| Pause / resume | Pause & hide / Resume in the toolbar |
| Order / density | Recommended → Alphabetical → Vault order; Comfortable / Compact |
| Diagnostics | ⓘ exports a safe local report |
| Retry without prompting | Retry, or Enter on an error with an empty search |
| Allow a keyring prompt | Activate the Unlock and retry button |
| Retry preferences | Click the footer’s preference error |

Copy-only is the default and cannot be switched into an always-visible list.
Ordinary search, selection and copy do not send OTP digits to the panel.
Choose **Reveal** to show only the selected account for manual entry. That
permission belongs to the current panel and expires after **30 seconds** or
when moving selection, searching, copying, closing, pausing, or detecting a
locked/unknown session. Background refresh does not extend it. A saved Visible
choice from v1.2.2 is ignored. Pins, recents, density, and sorting are retained.
Public lock-state polling
continues while the plugin service is loaded, including while its panel is
closed; vault list reads and WAL probes remain limited to open panels.
Recent ordering is frozen while a panel is open. Current-code changes use a
short fade that follows system reduced-motion preferences; hiding a code is
immediate.

Copying recalculates the selected account’s code. With five seconds or less
remaining it copies the **next** code and says “Next code copied”; that code
may not be accepted until the next period begins. Clipboard startup failures
show an error instead of a success highlight. By default the panel closes after
successful copy feedback.

The footer reports when the plugin last read the **local vault successfully**.
It does not report Proton cloud-sync status. While open, a metadata-only probe
checks the main database and WAL every second, with 200ms change debounce and a
15-second full-read fallback. Open and Refresh always request a new list. Slow
keyring/database operations can delay a read; bounded errors remain visible.
There is no item decryption while all panels are closed. Pins remain first in
every sort mode; Recommended also prioritizes recent copies. Compact mode puts
the selected next code in the footer to avoid changing row height.

## Settings

```sh
omarchy bar set io.github.mapski.proton-authenticator clipboardClearSec 20
omarchy bar set io.github.mapski.proton-authenticator closeOnCopy false --json
omarchy bar set io.github.mapski.proton-authenticator demoMode true --json
```

| Setting | Default | Range / behavior |
|---|---|---|
| `clipboardClearSec` | 20 | 5–120 seconds; legacy 0 no longer disables expiry |
| `closeOnCopy` | true | Close after successful copy feedback |
| `demoMode` | false | Fake public test accounts; never reads the vault/keyring or saves demo preferences |
| `panelSurface` | Follow theme | Follow theme, Frosted or Solid |

Set **Panel surface** with Omarchy’s widget configuration command:

```sh
omarchy bar set io.github.mapski.proton-authenticator panelSurface 'Frosted'
```

Follow theme adds a restrained tint when the native bar is clear or glassy.
Frosted keeps that tint even on an opaque bar, and Solid removes it. This
styles the panel locally, not through compositor blur. The content stays
opaque even if the desktop theme uses translucent popups.

Countdowns tick locally. Helper refreshes occur at code boundaries, account
selection and detected vault changes; the old `refreshIntervalSec` setting is
retired, as is the misleading `staleHours` hint. Health checks run periodically
without unlocking the keyring. Old preferences retain pins/recents and
default to Comfortable density and Recommended order.

## Security properties and limits

Security is a design priority, not a certification. See [SECURITY.md](SECURITY.md)
for the threat model and reporting guidance.

- **Local-only runtime.** No network requests, remote issuer images, telemetry
  or built-in update checks. Updates are explicitly performed by Omarchy/Git.
- **Read-only vault workflow.** SQLite opens the source read-only and creates a
  private encrypted snapshot in a fresh 0700 temporary directory, with a 0600
  database. Cleanup is scoped to files created by this installation. SQLite
  WAL handling can access companion files; this is not a promise of zero
  filesystem activity in the source directory.
- **Explicit formats.** TOTP SHA-1/256/512 and Steam are implemented. Other types
  are non-copyable unsupported rows. Authentication/decryption errors fail the
  request; the helper never guesses codes or returns seeds.
- **Bounded helper boundary.** Size/count limits, deadlines, validated IDs,
  fixed child arguments, capped output and plain-text labels. The shell gets
  labels and only deliberately exposed codes, never seeds or decrypted objects.
  Late list and copy replies are invalidated when panels close, pause, or a reveal is cancelled.
  Labels accept up to 256 Unicode scalars without splitting emoji; the 1MiB
  output and 1000-entry limits still apply.
- **Privacy without an unlocking surprise.** Ordinary reads do not request
  keyring unlocking. Unlock is an explicit action. Recent upstream formats
  encrypt labels too, so a private listing may decrypt entries to read labels;
  hiding codes is not a guarantee that only one entry is decrypted.
- **Session lifecycle.** The public Omarchy lock query is polled every second
  while the service is loaded. Missing, malformed, failed or timed-out replies pause and clear
  account details. Detected resume/clock gaps also clear them. Resume requests
  a fresh private list. This is bounded polling, not an immediate lock hook;
  a suspended/frozen shell cannot clear its own memory until it runs again.
- **Process hardening.** Sensitive Python workers disable core dumps and set
  Linux non-dumpability. Memory locking is best effort for current pages;
  future allocations and immutable Python copies are not guaranteed locked
  or erased. This does not isolate the plugin from malware running as you.
- **Clipboard ownership.** A managed copy helper checks the session at handoff
  and sends the code to its own `wl-copy --foreground --sensitive` process on
  stdin. Pause, detected lock, observer failure, or expiry ends only that
  ownership. It never reads the clipboard or runs a global clear that could
  erase a later selection. Closing the popup after success still allows paste.
  The startup acknowledgment checks for immediate process failure, not proof
  that a particular destination received the code. Clipboard managers may
  retain their own copy despite sensitivity/expiry; pasted applications have it.

Revealed codes can appear in screenshots. QML and Python cannot guarantee
cryptographic erasure of previously allocated strings. Omarchy plugins share
an unsandboxed shell process. Review the code and the documented boundaries.

## Compatibility and diagnostics

The local vault format is not a supported Proton integration API. Future
Proton or WebKit changes may require a plugin update. Fixtures cover legacy
plaintext labels and newer encrypted-label payloads; this is not a promise
that every future app version works.

```sh
~/.config/omarchy/plugins/io.github.mapski.proton-authenticator/bin/protonauth-list --check
```

`--check` reports readiness and no codes, but includes an account count.
For sharing, use the panel’s **ⓘ Export diagnostics** action. It explicitly
writes `diagnostics.json` in the plugin’s private state folder. The fixed report
contains plugin/runtime versions, capability names, typed status/error codes
and the last successful check time. It excludes paths, account IDs/labels,
counts, vault bytes, keys, codes and clipboard data. Nothing is uploaded.
`--probe` performs bounded database discovery and metadata checks only; it
never contacts the keyring or decrypts items. Do not post real account
names, codes, seeds, keyring data or vault files.

| Error / symptom | Next step |
|---|---|
| Missing dependency | Install the listed system packages; user-site Python packages are ignored |
| Vault unavailable | Open the official app and set it up once |
| Keyring locked | Use the explicit Unlock/retry action |
| Unsupported key storage | Use the official app’s keyring-backed storage; do not weaken vault protection |
| Unsupported schema / decryption failure | Report app/WebKit versions with a synthetic reproduction, never vault contents |
| Preferences unavailable / not saved | Click the footer to retry; malformed files require deliberate repair |
| Multiple vaults found | Resolve the active profile in Proton; the plugin will not guess by newest timestamp |
| Waiting for an unlocked session | Check that Omarchy shell IPC is available and unlocked; Resume after a manual pause |
| Copy failed | Check wl-clipboard and the Wayland session; retry without exposing codes |

## Removal and rollback

```sh
omarchy plugin remove io.github.mapski.proton-authenticator
```

This removes the plugin checkout/bar registration. It leaves the official app,
its vault/keyring and shared dependencies untouched. The plugin’s own state
folder `${XDG_STATE_HOME:-~/.local/state}/io.github.mapski.proton-authenticator`
contains an installation marker, ID-only preferences and any explicitly exported diagnostics; remove that folder
separately if you want to discard preferences. Do not delete similarly named
files belonging to another installation. Installer backups are documented by
`install.sh`/`uninstall.sh`; review `--dry-run` before cleanup.

For rollback use the saved prior plugin checkout and matching version, then
reload through Omarchy. Do not hard-reset unrelated installed changes.

## Development

```sh
omarchy plugin validate .
python3 -m py_compile bin/protonauth_list.py bin/protonauth_clipboard.py
node --test tests/*.test.js
python3 -m unittest discover -s tests -p 'test_*.py'
# Running Wayland session; synthetic popup only:
PROTONAUTH_QML_TEST=1 node --test tests/layout.test.js tests/refresh-integration.test.js
python3 tests/benchmark.py
```

Python tests need cryptography in the test environment (CI installs it explicitly).
Tests use public RFC seeds, encrypted synthetic vaults and fake clipboard/keyring
boundaries. The rendered regression checks card bounds, mixed code lengths,
long lists, five added accounts, scroll preservation and close-during-refresh.
A local integration test can exercise the real plugin updater against a local
Git remote; publication/update verification from GitHub requires an approved push.
CI checks helper/manifest version agreement. Dependabot proposes weekly updates
to the pinned GitHub Actions, test tools and disposable test container; runtime Python/crypto packages remain managed by
the system package manager, so those security updates also need to be kept current.

[Validation and compatibility](docs/validation-1.2.2.md) · [Release notes](docs/release-notes-1.2.2.md) · [Published 1.2.1 validation](docs/validation-1.2.1.md)

[Changelog](CHANGELOG.md) · [MIT license](LICENSE) © 2026 mapski.
