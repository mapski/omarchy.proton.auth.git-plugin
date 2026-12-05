# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses
[Semantic Versioning](https://semver.org/).

## [Unreleased]

## [2.0.1] - 2026-12-04

- Keep the clipboard selection tied to the copy helper. Pause, detected lock, or unavailable session state now cancels queued or in-flight copies and ends only the plugin's own selection without clearing a newer clipboard value.
- Check the session again at clipboard handoff and cover ownership cancellation with synthetic clipboard tests.

## [2.0.0] - 2026-12-04

- Require Omarchy 4.6+ for the 2.x series. Keep the signed v1.2.2 release as the pin for earlier systems.
- Copy without displaying the OTP on Enter or click. A separate, time-limited Reveal action shows only the selected account. Ignore the 1.x Visible preference while keeping pins, recents, sorting and density.
- Guide first-run setup and vault recovery from the panel with Open Proton, Setup help, and Retry. A keyring prompt is only allowed by the explicit Unlock and retry action.
- Use the native popup palette, adaptive bar icon, and Follow theme, Frosted, and Solid surfaces with an opaque content backing.
- Replace the gallery preview with a Frosted capture of a successful synthetic copy, with every code masked.
- Validate rendered behavior against official Omarchy 4.6.0.

## [1.2.2] - 2026-12-01

- Size the account viewport to complete measured cards within the host height limit, avoiding a chopped bottom code when opening either density. Preserve native scrolling and keyboard access to the final account.
- Fade in a changed current code using native reduced-motion settings. Hiding, closing and Pause cancel the fade immediately; no outgoing code is kept for animation.
- Ignore stale preference-read replies after a newer user edit, preserving Visible/Hidden, pins and save-error state. Normal close/reopen retains the chosen visibility; session recovery still starts private.
- Explain unsupported accounts in compact mode and reserve enough width for the explanation and bold codes.
- Keep legacy widgets and their folders intact when running the installer with `--no-enable`.
- Embed a complete synthetic panel capture in README and add rendered regressions for six-account clipping, large text, rollover motion and immediate masking.

## [1.2.1] - 2026-11-30

- Fix the startup `Service.qml` TypeError when the bar assigns its shared service after creating the panel. Wait for host assignment before creating a local fallback, while preserving standalone demo mode.
- Bind deferred service initialization to an owned one-shot timer so destroying a service cancels its pending startup.
- Add real Panel, BarWidget, fallback, demo, late-service and immediate-destruction regressions to both rendered CI profiles.
- Document a supported shell restart after updating and distinguish mutable upstream installation from exact-commit marketplace verification.

The 1.2.0 preview artwork and runtime dependencies are unchanged. Marketplace verification remains a separate exact-commit review.

## [1.2.0] - 2026-11-29

- Fix stale account lists after WAL-only additions, edits and deletions. Add metadata probes, bounded coalescing, a full-read fallback and visible Refresh/Ctrl+R.
- Fix supplementary Unicode labels crossing the Python/QML boundary; retain all response/parser limits.
- Remember Visible/Hidden across normal close/reopen while retaining private resume after lock, suspend, observer failure or Pause.
- Add 30-second reveals, Pause & hide, fail-closed public session-lock polling and fresh private resume. Cancel stale copy acknowledgments as well as list replies.
- Add native density/sort controls, stable compact rows, selected next-code preview, local check time, translations/RTL plumbing and accessible control names without OTP announcements.
- Add explicit safe diagnostics export, synthetic WAL-to-QML integration tests and isolated stable/advisory preview CI.
- Require Omarchy 4.5 public APIs. Keep the Python helper and existing clipboard-owner expiry; defer Rust migration.

Marketplace verification is separate from this release and applies to an exact commit.

## [1.1.0] - 2026-10-23

### Fixed
- Honor URI algorithms/digit counts and explicit Steam types; never guess a TOTP
  code for an unsupported entry.
- Invalidate stale helper replies after close, privacy/reveal changes and reloads.
- Keep preference-save errors visible after closing a panel; preference replies
  use their own real/demo context and revision guards.
- Preserve list identities/scroll position at OTP changes and account additions;
  keep header/footer outside the capped, clipped scrolling account list.
- Match card padding to scaled font/layout metrics, including fractional scaling.
- Recompute copied codes and report startup failures; acknowledge next-period copies.

### Added
- Private-by-default reveal, fuzzy search, pins/recents, keyboard shortcuts,
  local issuer glyphs, theme accents, optional close-on-copy and a local-vault age hint.
- Shared service, per-panel reveal permission, ID-only atomic preferences and
  visible retryable preference errors.
- Nonprompt libsecret reads, dump protection, bounded parser/process interfaces,
  and a detached sensitive clipboard owner that expires only its own selection.
- RFC/Steam/encrypted-vault, prefs/lifecycle/clipboard regressions and security policy.
- Privacy-safe bug-report template, weekly GitHub Actions dependency proposals
  and helper/manifest version agreement checks.

### Changed
- System-only Python dependencies; pyotp is no longer needed. No native build step.
- Clipboard expiry is mandatory (5–120 seconds). Legacy disabled expiry migrates to 20.
- Local countdown/boundary refresh replaces refreshIntervalSec polling.
- Document Python erasure/memory-lock limits and clipboard/SQLite trust boundaries.

Published on GitHub as [v1.1.0](https://github.com/mapski/omarchy.proton.auth.git-plugin/releases/tag/v1.1.0).
Marketplace verification is tracked separately from the release.

## [1.0.2] - 2026-10-17

### Fixed
- Use a shared width for the countdown and Next-code column so mixed six- and
  eight-digit accounts stay aligned.

### Changed
- Replace the old desktop crop with a crisp high-DPI render of four demo
  accounts, including an eight-digit code. No real accounts or codes are shown.
- Rendered regression now checks alignment across mixed code lengths.

## [1.0.1] - 2026-10-17

### Fixed
- Long account lists now scroll within the popup instead of painting beyond
  its capped border. Search resets scrolling and keyboard navigation reveals
  the selected card.
- Card heights follow the text and countdown's implicit size, including theme
  font metrics, so their borders enclose the contents.

### Added
- Rendered demo-only layout regression against installed Omarchy components.
- About description and current version in the README.

No new runtime dependencies.

### Security
- Clipboard auto-clear no longer pulls `wl-paste` output into the persistent
  Quickshell process (marketplace review #9048). A short-lived
  `bin/protonauth-clipcheck` child compares at most `len(code)+1` bytes of
  text under a 2 s timeout (KILL after 3 s) and prints only `match` /
  `nomatch`; the code reaches it on stdin, never argv. Non-text clipboards
  are left alone. Helper keyring reads, JSON output and wall-clock runtime
  are likewise bounded, and both Process{}es have a watchdog.
- `install.sh` stages into a fresh `mktemp -d` folder instead of the
  predictable `.<id>.install.<pid>`, and only ever removes folders it created
  in the same run (marketplace review #9048).
- The helper's `protonauth-idb-*` temp dir is created with `mkdtemp()`,
  stamped with a per-installation id marker and always removed by the helper.
- `uninstall.sh` removes temp dirs only with a matching installation marker, and
  plugin folders/backups only if they are real, user-owned folders whose
  manifest declares the expected id; everything else is left alone.
- Issuer/account labels are rendered as plain text (no rich text/remote
  images), and copied codes are passed to `wl-copy` on stdin instead of argv.
- Helper: temp copy removed on SIGTERM/SIGHUP/SIGINT, snapshot file `0600`,
  generic errors no longer echo exception text, `secret-tool` called by
  absolute path.
- `shell.json` and plugin-folder backups use fresh, never-reused names; legacy
  folders are only retired if their manifest carries the legacy id.
- CI: actions pinned to commit SHAs, `persist-credentials: false`, ruff lint.

## [1.0.0] - 2026-09-27

First public release.

### Added
- `BarWidget.qml` entry point that loads `Panel.qml` and forwards the panel
  lifecycle, following Omarchy's plugin develop guide (supports
  `omarchy-shell shell summon|hide`).
- Bar widget with a searchable dropdown of Proton Authenticator TOTP codes:
  current code, next code and a countdown ring per account; click or Enter to copy.
- `protonauth-list` helper that reads the official app's local vault read-only
  and prints labels + codes as JSON (seeds never leave the helper process).
- `protonauth-list --check` self-test (deps, vault, keyring) that prints no codes.
- Clipboard hygiene: copies are marked sensitive (`wl-copy --sensitive`) and
  auto-cleared after 20 s (configurable, only if the clipboard still holds the code).
- Code turns the theme's urgent colour in its last 5 seconds.
- Friendly status hints for every helper error code.
- `protonauth-list --demo` and a `demoMode` widget setting: fake accounts for
  screenshots and trying the UI (never reads the vault).
- Monochrome, theme-following bar icon drawn natively with `QtQuick.Shapes`
  (like Omarchy's built-in Dropbox/Tailscale marks) plus `assets/icon.svg`
  using `currentColor`.
- Startup health check (`--check`, no codes) drives the icon state; codes are
  dropped from memory when the panel closes.
- `preview.png` for the Omarchy plugin marketplace.
- Idempotent `install.sh` / `uninstall.sh` with `--dry-run`, backups and no sudo.
- CI: shellcheck, JSON validation, Python compile and Model.js unit tests.

### Changed
- Plugin id renamed from `mp.protonauth` to `io.github.mapski.proton-authenticator`
  (the `io.github.<user>.<name>` form from Omarchy's develop guide; `omarchy.*` is reserved)
  (repo: `mapski/omarchy.proton.auth.git-plugin`). `install.sh` migrates the old
  widget's bar placement and settings automatically.
