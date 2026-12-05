# Security policy

This community plugin handles authentication material. We prioritize correct
codes, limited exposure, bounded external inputs and conservative failure.
Marketplace verification is not a security audit or certification.

## Supported version

Security fixes target the current stable release, **2.0.1**. The signed
**v1.2.2** release remains available as a compatibility pin for older Omarchy
installations. Keep the official app and system runtime dependencies updated.

## Reporting

Use GitHub private vulnerability reporting if it is enabled for this repository.
If it is unavailable, open an issue asking for a private contact without details
of the vulnerability. Never attach a real vault, seed, code, account list,
keyring output or clipboard content. Public RFC seeds and synthetic fixtures
are the preferred way to reproduce problems.

## Trust boundaries

The official Proton app owns accounts, sync and encrypted storage. This helper
reads its local database and Secret Service key, computes codes in a separate
process, and emits a bounded JSON view to the unsandboxed Omarchy shell.
Normal lists request no OTP digits, and copies write directly from the helper
to the sensitive Wayland clipboard owner. A separate, scoped reveal may send
the selected account's current and next values to the shell. Late or unmatched
reveal replies are masked before publication. Encrypted labels may still
require decrypting every item inside the helper. Nothing here is an
application-specific keyring access policy or a defense against same-user malware.

Core dumps and Linux dumpability are disabled for sensitive workers. Best-effort
locking covers currently allocated pages only; Python/crypto/Qt copies, future
allocations, allocator reuse and erasure are not guaranteed. No claim of reliable
zeroization is made. Root/privileged processes remain outside this boundary.

The source SQLite connection is read-only; backup snapshots contain encrypted
records and use private permissions. WAL/SQLite companion-file behavior is not
reimplemented or guaranteed side-effect free. Snapshot ownership markers scope
cleanup. Database discovery, rows, labels, keys, stdin/stdout and child runtime
are bounded; unexpected crypto/schema errors return no partial codes.

Ordinary keyring access does not request Unlock; a bounded libsecret worker
loads only already-unlocked items. The panel's explicit **Unlock and retry**
action may show a system prompt. Ordinary **Retry** does not request a prompt.
Children use absolute executable paths, stdin for code transfer, closed inherited
file descriptors and a reduced environment. Codes/seeds never belong in argv,
logs, persisted preferences or screenshots used for reports.

The managed copy helper expires or cancels only its own foreground wl-copy process.
It cannot revoke copies made by clipboard managers or destination applications.
The sensitive hint is advisory, and wl-copy’s internal storage is outside this
plugin’s control. Successful startup is not proof of end-to-end paste delivery.

Preferences contain account IDs, density, sort order, pins, recents and a legacy
visibility field ignored by this branch, not labels or
codes. IDs can still reveal usage patterns to a process that can read your user
files or process arguments. State uses private permissions and atomic writes;
read/save errors remain visible and can be retried. Version 1.2.2 rejects
late preference-read replies after newer local edits, including their error state.

Reveals expire after 30 seconds without renewal from background refresh.
Changing selection or search, copying, pausing, and closing the revealing
owner clear its permission. The copy acknowledgement is scoped to the panel
that requested it. Public lock IPC polling runs every second while the service
is loaded, including when the panel is closed. Unknown state fails closed.
Normal close/reopen always starts copy-only and does not restore any reveal.
This does not guarantee instantaneous concealment on lock or while the shell is
suspended. The managed copy requires a fresh unlocked session before it writes.
Pause, detected lock, or loss of the session observer revokes in-flight copies
and ends the helper's own selection. No global clipboard clear is used. Code-change motion renders
only the new value; masking and teardown cancel it immediately. Reduced motion
disables this transition.

Revision probes hash bounded DB/WAL metadata only and do not access keys/items.
A full read racing a source change retries once, then fails with a typed error.
Multiple matching vaults fail closed rather than choosing a profile heuristically.
Unicode labels are bounded by scalars; malformed surrogate values are replaced
in helper labels and rejected at the QML response boundary. Authentication,
schema, whole-response and row-count limits are unchanged.

Diagnostics export is opt-in, local, allowlisted and atomic with private file
permissions. It contains only versions, capabilities, typed states/error codes
and check time; no account data, paths, counts, keys or clipboard contents.
Tests must use synthetic fixtures and isolated keyring/clipboard boundaries.

## Review expectations

Review changes to URI/OTP semantics, keyring prompting, parsing/bounds, temporary
file ownership, subprocess lifecycle, clipboard expiry, asynchronous UI state,
multiple panels and update/install scripts. Require synthetic regressions for
new formats and privacy races, real QML layout checks for UI changes, and the
standard Omarchy updater integration before publication. Document review gaps
and runtime evidence rather than claiming universal security superiority.
