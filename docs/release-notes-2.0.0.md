# Proton Authenticator 2.0.0

**Copy 2FA codes without showing them. Keep the official Proton Authenticator
app for sign-in, account management, and sync.**

- Press Enter or click an account to copy its code without sending the digits
  to the panel. Reveal a single selected account for up to 30 seconds only
  when you need to type a code manually.
- Get help from the panel when setting up Proton, opening an empty vault,
  or recovering from an error. Only **Unlock and retry** can request a system
  keyring prompt. The panel never handles Proton credentials or installs packages.
- Choose **Follow theme**, **Frosted**, or **Solid**. Frosted adds a local tint,
  not compositor blur. The account content stays opaque, and the README's
  Compact preview uses synthetic accounts with every code masked.

## Upgrade or stay pinned

**Requires Omarchy 4.6 or newer.** On a supported system, update the existing
Git-managed plugin and restart the shell:

```sh
omarchy plugin update io.github.mapski.proton-authenticator
omarchy restart shell
```

Pins, recent copies, sorting, and density carry over. The old always-visible
preference is ignored. Fresh installs and the v1.2.2 pin are documented in
the [README](https://github.com/mapski/omarchy.proton.auth.git-plugin/blob/v2.0.0/README.md).

For earlier Omarchy versions, keep the signed
[v1.2.2 release](https://github.com/mapski/omarchy.proton.auth.git-plugin/releases/tag/v1.2.2).
Run its installer from the verified tag checkout for a file-copy installation.
A detached checkout in Omarchy's Git-managed plugin directory is not a pin.

Marketplace verification is separate and covers an exact commit. This release
does not change the status of the previously reviewed snapshot.
