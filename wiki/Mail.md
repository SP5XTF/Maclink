# Mail

The sidebar **Mail** section holds the folders:

| Folder | Contents |
|---|---|
| **Inbox** | messages received from Winlink; unread ones are bold, the count shows in the sidebar and on the Dock icon |
| **Outbox** | messages waiting for the next connection; **Edit** changes a message before it goes |
| **Sent** | messages already delivered to a gateway or station |
| **Archive** | messages put aside |
| your folders | **New folder…** in the sidebar; rename or delete with a right click (a deleted folder's messages go to Archive) |

## Writing

**New message** in the toolbar. A recipient is a callsign (`SP5ABC`) or an
e-mail address; separate several with commas. To and Cc suggest addresses
from **Contacts**. Attachments are added with the paperclip button.

- A message must have a body: Winlink rejects empty messages and Pat silently
  skips them. Maclink refuses to send an empty message and marks one in the
  Outbox with an orange warning.
- Winlink carries ISO-8859-1 text. Letters outside it (Polish ą, ę, ł, ś, ż…)
  are replaced with plain letters; the compose window warns about it.
- Large attachments make the radio session long: at a few dozen bits per
  second one kilobyte takes minutes.
- **P2P only** keeps the message away from the Winlink server: it goes only
  in a direct [P2P](P2P-and-Radio-only) session with its recipient.

## Finding and organising

Above the list: search (subject, sender, recipients and body; case and Polish
letters do not matter) and sorting (newest, oldest, sender, subject — kept per
folder). Select several messages with Shift (range) or Cmd (single ones) and
delete, move or archive them together; **Delete** removes the selection.
**Move to** or the right-click menu moves messages between folders. Deleted
messages go to the macOS Trash.

## Contacts

Addresses you write to are saved in **Contacts** automatically. Give them
names, add new ones or delete them there.

## Position report

**Position report** (toolbar) puts your position — typed, from the centre of
your locator or from macOS Location Services — with a short comment into the
Outbox; it is sent with the next connection and shows on Winlink position maps.

## Where the mail lives

Maclink uses Pat's mailbox (`~/Library/Application Support/pat/mailbox/<CALL>`),
so a standalone Pat on the same Mac sees the same messages. New-mail
notifications: see [Notifications and updates](Notifications-and-Updates).
