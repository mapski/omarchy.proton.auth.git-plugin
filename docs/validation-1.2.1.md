# 1.2.1 validation

Patch based on published v1.2.0, commit
`95280172b31f2b0984e7c105593a1b7301efbac5`. Published tags are preserved.

## Startup regression

The real Panel and BarWidget reproduced the deferred `Service.qml` startup
exception on two machines running Omarchy 4.5.0-3, Quickshell
0.3.2.r7.g2b4501a-1 and Qt 6.12.0. The installed files on the reporting machine
matched the release. The shared service continued to initialize; the exception
came from a temporary local service destroyed during host assignment.

Tests were written before applying the correction. The original source failed
the panel/widget startup tests, the no-host ownership assertion, and the
immediate-service-destruction test. All seven cases pass after the Panel gate
and service-owned startup timer changes. The other cases exercise a late shared
service, local fallback and standalone demo. Standalone non-demo panels wait for
host assignment; they are not a separate advertised entry point.

## Checks

- Both physical machines: **67 Node tests**, **50 Python tests**, and **nine
  QML runtime tests** passed. Unit-only Node runs explicitly skip ten graphical
  or runtime cases; those are exercised separately where applicable.
- Both headless rendered profiles: seven startup lifecycle cases, WAL-only
  account refresh, privacy across close/reopen and simulated session changes,
  both densities, and one/1,000-account layouts passed (**13 cases per profile**).
- Static checks: shellcheck, Python lint/compilation, manifest validation,
  version consistency and whitespace checks passed.
- Existing installation ownership tests exercise fresh installation, idempotent
  reinstallation, scoped backups and removal while preserving foreign files.
- The preview image bytes remain identical to v1.2.0; this patch does not change
  panel layout or the complete three-account preview framing.

The stable fixture uses Omarchy `ac2690cd7be4f47e4a255f5e2e78d904d436b068`;
the advisory 4.6.0-rc1 fixture uses
`745271ccd293fc2e7a233b269004a9926a5c6cb4`. Both use the repository's pinned
Quickshell rebuild and dated package snapshot, private D-Bus, and headless
Wayland with no host credentials or session sockets mounted. The separate
physical-machine runtime checks exercise the installed Omarchy-packaged
Quickshell. Test fixtures use synthetic accounts and fake external session
boundaries; they do not reveal user accounts or physically suspend the machines.

## Release and security boundaries

The runtime correction changes service ownership and deferred initialization.
The Python helper change is its version string only. Vault/keyring/OTP handling,
clipboard ownership, privacy policy, dependency requirements, installer
capabilities and marketplace installation classification are unchanged. This
scoped review and these tests are not a security certification.

Actual supported update and shell-restart checks on both machines, restoration
of the canonical upstream URL, preserved settings, exact-source signed identity,
required remote CI, and fresh public archive verification are release gates.
Private receipts record the exact candidate and installed bytes. A published
release or green CI does not imply marketplace approval: the verification
request and registry must independently cover the final exact commit.

Compatibility evidence is limited to the tested profiles. See the
[1.2.0 validation](validation-1.2.0.md) for broader feature-test history and
limitations. No system packages were upgraded as part of this patch.
