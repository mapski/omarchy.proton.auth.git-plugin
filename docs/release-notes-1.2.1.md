# Proton Authenticator 1.2.1

Fix a startup exception that could appear when Omarchy assigned the panel's
shared service after creating it. The panel now waits for its host before
creating a local fallback, and deferred initialization is canceled when a
service is destroyed. Standalone demo and fallback behavior remain supported.

Seven real-component lifecycle regressions now run in both rendered CI profiles.
The patch was exercised on two Omarchy 4.5.0-3 machines with Quickshell 0.3.2.r7
and Qt 6.12.0, alongside the existing refresh and privacy tests. See
[validation details](https://github.com/mapski/omarchy.proton.auth.git-plugin/blob/v1.2.1/docs/validation-1.2.1.md).

Update and start the installed code afresh:

```sh
omarchy plugin update io.github.mapski.proton-authenticator
omarchy restart shell
```

The supported restart refuses to interrupt an active session lock. Unlock the
desktop locally before restarting. Existing preferences and the complete
three-account preview artwork are retained. Requirements remain Omarchy 4.5 or
newer with the documented Python, Secret Service and clipboard dependencies.

Marketplace verification is a separate exact-commit review. The updater follows
mutable upstream HEAD; prior verified snapshots do not cover this new release.
