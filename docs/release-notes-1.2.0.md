# Proton Authenticator 1.2.0

New accounts saved locally by Proton now appear without waiting for an OTP rollover or reopening the panel. WAL-aware probes, a 15-second fallback, and a visible Refresh action handle local changes while keeping the helper queue bounded. “Checked” reports a successful local read, not cloud-sync completion.

Long emoji and mixed-language account labels are supported consistently across Python and QML. Authentication, schema, 1MiB response and 1000-entry limits remain in force.

The panel adds Comfortable/Compact density, Recommended/Alphabetical/Vault sorting, clear selection and pin state, and a selected next-code preview. Native theme/scale/motion, English translation fallback and RTL support use Omarchy 4.5 public APIs. Tab focuses controls; Ctrl+Tab switches bar panels.

Reveals expire after 30 seconds. Pause & hide clears account details; public lock polling and detected resume gaps also clear sensitive state. Resume starts private. Polling is not an immediate lock event, Python/Qt memory erasure is not guaranteed, and existing detached clipboard owners keep their original lifetime.

Normal close/reopen remembers your Visible/Hidden choice. The public lock-state
observer stays active while the service is loaded so lock/suspend and observer
failures between openings still force a private resume. Closing the panel clears
account details and stops vault list reads and WAL probes.

The ⓘ action exports a private, local, allowlisted diagnostics report without account/clipboard/key material. No telemetry, remote images, new runtime network requests or vault writes are added.

Requires Omarchy 4.5 or newer and a maintained system runtime. Python remains the helper; Rust migration is deferred. Update with:

```sh
omarchy plugin update io.github.mapski.proton-authenticator
```

Validation includes 67 Node tests, 50 Python tests, isolated stable 4.5 and advisory 4.6 RC Wayland checks, and owner-confirmed official-app refresh and private resume on the desktop. See [validation details](https://github.com/mapski/omarchy.proton.auth.git-plugin/blob/v1.2.0/docs/validation-1.2.0.md) for tested profiles and limitations. Marketplace verification is a separate exact-commit review; prior verification does not cover this release.
