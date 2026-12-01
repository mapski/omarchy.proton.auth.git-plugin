# Proton Authenticator 1.2.2

The panel now opens on complete account cards in Comfortable and Compact modes,
including larger text. Long lists keep native scrolling and keyboard navigation.
On outputs too short for even one complete card, scrolling remains available.

Current codes fade in briefly when they change. Hiding, closing and Pause remove
codes immediately; reduced-motion settings disable the transition. The animation
never retains an outgoing code for a crossfade. Compact mode also explains
unsupported entries instead of showing a code-shaped placeholder.

Normal close/reopen remembers Visible or Hidden. A late settings read can no
longer overwrite a newer choice or discard pins. Lock, suspend, unavailable
session status and Pause still return to a fresh private view.

The legacy installer’s `--no-enable` mode now leaves the active old widget and
its folder intact while staging the replacement. The README includes an actual
panel capture with synthetic accounts, plus a Compact preview.

Requirements are unchanged. No dependency migration, Rust helper, vault format,
OTP algorithm or clipboard-owner changes are included. See
[validation details](https://github.com/mapski/omarchy.proton.auth.git-plugin/blob/v1.2.2/docs/validation-1.2.2.md).

Both test machines passed 70 JavaScript tests, 50 Python tests and 13 native QML
runtime/layout checks. Privacy tests cover normal Visible/Hidden close/reopen,
private resume and immediate masking during animation, using synthetic data.

Update and start the installed service code afresh:

```sh
omarchy plugin update io.github.mapski.proton-authenticator
omarchy restart shell
```

The supported restart refuses to interrupt an active session lock. Existing
preferences are preserved. Marketplace verification remains a separate
exact-commit maintainer decision; the updater follows mutable upstream HEAD.
