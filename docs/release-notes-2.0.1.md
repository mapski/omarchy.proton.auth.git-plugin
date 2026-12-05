# Proton Authenticator 2.0.1

This security update fixes a race in which an in-flight copy could outlive
Pause or the session lock. The copy helper now checks the session at handoff
and keeps the clipboard process under its control. Pause or a detected lock
cancels the copy and releases only the selection owned by the plugin. A newer
clipboard value is left alone. The plugin cannot revoke a copy already retained
by a clipboard manager or another application.

**Requires Omarchy 4.6 or newer.** On a supported system, update the existing
Git-managed plugin and restart the shell:

```sh
omarchy plugin update io.github.mapski.proton-authenticator
omarchy restart shell
```

The signed [v1.2.2 release](https://github.com/mapski/omarchy.proton.auth.git-plugin/releases/tag/v1.2.2)
is unchanged and remains the compatibility pin for older Omarchy versions.
It does not include this fix. Marketplace verification is separate from the
GitHub release.
