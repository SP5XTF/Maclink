# Notifications and updates

Settings → **Notifications**.

## New mail

After a session (manual, scheduled or P2P) that brought new messages, macOS
shows a notification and the Dock icon shows the number of unread messages.
macOS asks for permission the first time; change it later in System Settings →
Notifications → Maclink. [Chat](Chat) notifies about a connection and new
messages while Maclink is in the background.

## New versions

With **Check for new Maclink versions** on (default), Maclink asks GitHub once a
day for the latest published release. When it is newer than the running copy:

- a bar appears at the top of the window: **What's new** (release notes),
  **Download** (opens the `.dmg`), **Skip this version**, × (remind later);
- macOS shows a notification (once per version); clicking it opens the release
  page.

Manual check: **Maclink menu → Check for Updates…** or **Check now** in Settings.

Privacy: the check is one anonymous HTTPS request to
`api.github.com/repos/SP5XTF/Maclink/releases/latest`; only the app version is
sent (in the User-Agent header). Drafts and pre-releases are ignored.

Releases are looked up in [SP5XTF/Maclink](https://github.com/SP5XTF/Maclink/releases)
(a build from a fork uses its own repository; see [Building](Building#releases)).

## Installing an update

1. Download the new `Maclink-<version>.dmg`.
2. Quit Maclink, open the `.dmg` and drag Maclink to **Applications**,
   replacing the old one.
3. If Gatekeeper blocks it (builds that are not notarized): System Settings →
   Privacy & Security → **Open Anyway**.

Settings, radio profiles, password (keychain), mail, contacts and history stay.
