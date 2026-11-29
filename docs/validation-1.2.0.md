# 1.2.0 validation — 2026-11-29

Release based on `7b3a258c190331d26e92f81705b66a92fa7f3761`. The original 1.1.0 tag is preserved. Marketplace verification and installation classification remain separate from GitHub release publication.

## Completed evidence

- Node: **67 passed**, three optional rendered tests skipped in the unit-only command. Python: **50 passed**. Rendered and real-process tests run separately below.
- Python synthetic fixtures: WAL-only first/add/edit/delete, database replacement, same/coarse timestamps, ambiguous profiles, busy database recovery, bounded concurrent-read retry, encrypted/clear labels, Unicode scalars, malformed input, RFC/Steam OTPs, keyring and clipboard ownership boundaries.
- Executed QML service methods: bounded queue, direct-action priority, 15-second fallback scheduling, late list/copy replies, close, pause, unknown/locked session, fresh private resume and fixed reveal deadline. Session process failures and exact lock-response grammar are tested separately.
- Real QML Process + SQLite integration: 100 hidden entries, WAL-only addition, unchanged main-DB timestamp, at most 10 helper requests. Commit-to-QML-model latency was **1,216ms on the desktop** (target ≤2,000ms). This excludes Proton cloud sync; it starts after a local commit.
- Rendered desktop and isolated Wayland tests: search/navigation, native controls, long-list scrolling, insertion, rollover, close in flight, density/sort/pause controls, Unicode editor commit, live RTL/theme switching and reduced motion. Unexpected desktop dismissal is detected and reported separately; it is not treated as a passing run.
- Desktop scale/edge fixtures passed at 100% top, 125% bottom, 150% left and 200% right with an 18px base font. These are synthetic output/anchor fixtures, not physical multi-monitor moves.
- The installed candidate was backed up, copied with byte verification and loaded through the supported shell restart. Safe runtime status reports 1.2.0; demo open/refresh/close succeeded and the prior `demoMode=false` setting was restored.
- Independent whole-candidate review found two lifecycle races (stuck copy feedback after automatic cancellation, and stale reply/dispatch before the resume timer). Four failing regressions were added, both races fixed, and the reviewer rechecked all 24 service/session tests. No Critical or Important review finding remains open.
- Synthetic helper benchmark: 100 entries, 1.65ms read / 1.64ms CPU; 1,000 entries, 11.49ms read / 11.44ms CPU. Metadata probe average 0.013ms. These in-process numbers substitute public fixture keys and a known DB location; they exclude process startup, directory discovery, keyring and UI time. The separate QML integration measures real helper processes.
- Manifest validation, Python lint and shellcheck pass. CI tools and Actions are pinned; test image uses a reviewed immutable base, dated Arch package snapshot and exact Omarchy source. Dependabot proposes updates, not automatic merges.
- Final rerun on November 29: 67 Node and 50 Python tests passed, plus lint, manifest and whitespace checks. Both isolated stable/advisory matrices passed WAL refresh, both densities, one-row and 1,000-row rendered checks. The owner confirmed a disposable official-app entry refreshed and lock/unlock and suspend/resume returned with codes hidden. These are owner-observed desktop results, not instrumented timing or physical multi-monitor coverage.
- Owner review found Visible resetting to Hidden on ordinary close/reopen. A real-QML regression reproduced the problem before the fix. Keeping public session observation and clock sampling active between openings preserves the choice, without closed-panel vault lists or probes. The regression checks both choices after more than four seconds closed, a lock while closed, observer failure/recovery, a simulated suspend gap and the absence of closed-panel list/probe calls. The desktop regression passed after the fix; the same fixture runs in CI. The owner then confirmed that both choices persist on the desktop.

## Isolated matrix and retained receipts

Stable uses Omarchy `ac2690cd7be4f47e4a255f5e2e78d904d436b068` (4.5.0); the advisory 4.6.0-rc1 profile uses `745271ccd293fc2e7a233b269004a9926a5c6cb4`. The final fixture builds Quickshell 0.3.2 source `4f508be500dea6e5732cc3d50382a0048b17e7b1` against the same snapshot's Qt 6.12.1, with cryptography 50.0.2, private D-Bus and headless Sway. No host session sockets or credentials are mounted. A build/runtime Qt mismatch fails rendered checks.

Initial density/WAL runs passed but disclosed a distro Qt ABI mismatch; those runs are not the final release gate. Expanded 1/1,000-row tests also exposed a fixed-delay locale assumption. The fixture now waits, with a bounded deadline, for both asynchronous locale loading and mirrored geometry, then checks plain ASCII OTP order. Original failures are retained. Final rebuilt-matrix receipts, exact candidate hashes and the final security report are linked from the private implementation checkpoint; absence of a passing receipt remains a release gate.

## Boundaries and remaining release gates

Preview follow-up (2026-11-29): recaptured both densities on the desktop with
the same three public demo accounts. The capture now fails if any account card
is clipped; this check reproduced the previous six-account framing failure and
passed for both corrected images. Full panel borders and footers were visually
checked. `preview.png` uses the Comfortable capture. Only the capture fixture,
preview assets and documentation changed; production panel sizing and scrolling
are unchanged. Reproduce in a Wayland session with an absolute output path:

```sh
PROTONAUTH_LAYOUT_DENSITY=comfortable PROTONAUTH_LAYOUT_PREVIEW=/tmp/protonauth-comfortable.png node tests/capture-preview.js
PROTONAUTH_LAYOUT_DENSITY=compact PROTONAUTH_LAYOUT_PREVIEW=/tmp/protonauth-compact.png node tests/capture-preview.js
```

The host is Omarchy 4.5.0-3, Quickshell 0.3.2.r7.g2b4501a-1, Hyprland 0.56.2-4, Qt 6.12.0, Proton 1.1.6-2, Python 3.14.8, cryptography 50.0.2 and SQLite 3.54.0. Compatibility is evidence for these profiles, not all future updates or architectures.

The host's WebKitGTK 2.54.1 is in the affected range of [WSA-2026-0007](https://webkitgtk.org/security/WSA-2026-0007.html). A supported full Omarchy system update to a fixed package/backport needs separate owner approval; no partial Arch upgrade or host package change was made. Repeat app-format/runtime checks after that maintenance.

Source annotations do not establish screen-reader interoperability. A real IME composition session and actual multi-monitor movement are not certified by the automated fixtures. Official-app creation and hardware lock/resume were confirmed separately by the owner, without sharing account details or codes. No real user vault, OTP, account list or clipboard contents are used in test artifacts. Session polling has a bounded observation delay and cannot run while frozen.

Independent candidate review, a scoped security diff audit and owner review preceded release preparation. The scoped audit reported no findings; a separate focused review of the subsequent close/reopen correction found no Critical or Important issues. These reviews are not a security certification. Remote CI, signature verification and the public updater are checked against the final release commit. Marketplace validation must independently cover that exact commit; a release or a green CI run does not imply marketplace approval.
