# Installation

**Requirements:** a Mac with Apple silicon, macOS 13 or later, a Winlink
account (or create one in the app), a radio with a sound interface and CAT.

1. Download `Maclink-<version>.dmg` from **Releases**.
2. Open it and drag **Maclink** to **Applications**.
3. Start Maclink. If macOS says the app cannot be opened (builds that are not
   notarized), open **System Settings → Privacy & Security** and click
   **Open Anyway**.
4. Before the first modem start Maclink asks macOS for **microphone** access.
   Allow it: the modem receives audio from the radio through the sound input.
   If you refused, turn Maclink on in System Settings → Privacy & Security →
   Microphone (Maclink opens that pane and explains it in the log).

**Updates.** Maclink tells you when a new version is published; download the
new `.dmg` and replace the app in Applications — see
[Notifications and updates](Notifications-and-Updates).

Nothing else needs to be installed: Pat, the modem and Hamlib `rigctld` are
inside the app. Next: [Getting started](Getting-Started).
