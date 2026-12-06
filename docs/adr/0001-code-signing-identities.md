---
status: accepted
---

# Separate signing identities and bundle IDs for Debug, PR preview and release builds

macOS ties Jitouch's Accessibility permission to its bundle ID plus its code signature. An ad-hoc signature changes with every build, so the permission is lost on every rebuild or update. Older versions worked around that by running `tccutil reset` on startup. The project has no paid Apple Developer membership, so Developer ID signing and notarization aren't available. We therefore use three identities, each with its own bundle ID and its own Accessibility entry:

| Build | Bundle ID | Signed with | Status |
|---|---|---|---|
| Debug | `app.jitouch.Jitouch.debug` | each developer's own certificate (Apple Development or self-signed), set in the gitignored `Config/Local.xcconfig`; ad-hoc if absent | implemented |
| PR preview | `app.jitouch.Jitouch.preview` | a self-signed **preview** certificate, available to CI only for PRs from branches in this repository | decided, not implemented |
| Release | `app.jitouch.Jitouch` | a self-signed **release** certificate, available only to a protected release job (GitHub environment with required approval) | decided, not implemented |

A stable certificate keeps the permission across builds. Separate bundle IDs keep the three builds from sharing a permission, preferences or login item.

The preview and release certificates are separate because a leaked certificate lets anyone sign an app that inherits Jitouch's Accessibility permission on users' Macs, which is enough to read keystrokes and inject input. Any PR branch can change the workflow and print a secret it can read. So PR builds must never have access to the release certificate. A leaked preview certificate only affects people who installed previews.

## Consequences

- The release certificate must be backed up. Losing it, or switching to a different one later (including Developer ID), forces every user to grant Accessibility once more.
- Users upgrading from the earlier ad-hoc-signed releases need a single Accessibility-only reset on first launch of a self-signed release. The `tccutil` reset on every launch goes away.
- Gatekeeper still treats self-signed builds as coming from an unidentified developer: users approve the first install once via System Settings → Privacy & Security → Open Anyway. Sparkle updates and preview builds fetched with `gh` aren't quarantined, so they don't trigger that again.
- Fork PRs get no signed preview build, since GitHub withholds secrets from them.
- Preview and release builds can be installed side by side, but only one Jitouch should run at a time, or both react to the same gestures.
