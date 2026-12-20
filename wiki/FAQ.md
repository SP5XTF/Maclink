# FAQ

**Is this VARA?** No. Maclink uses XaraNext, an independent VARA-compatible
modem. It is not affiliated with EA5HVK.

**Will it stop working on 1 January 2027?** VARA HF 4.9.3 and FM 4.4.3 withdrew
the planned keying change and stay compatible; Maclink keeps the current keying.
Future VARA versions could change that.

**Why are my Polish letters replaced?** Winlink carries ISO-8859-1 text.

**Can I use my standalone Pat as well?** Yes. Maclink has its own Pat
configuration but shares the mailbox, so both see the same messages.

**Intel Macs?** Not supported (Apple silicon only).

**Which radios work?** Tested: FT-710 (HF, with FT-710 Control or built-in
Hamlib), IC-706MKIIG (FM), IC-9700 (FM). Others supported by Hamlib should
work — please report results in Issues.

**Does the chat work with VarAC?** No. VarAC's protocol is closed. Maclink's
chat talks to another Maclink or a plain-text VARA terminal. See [Chat](Chat).

**Can I use ARDOP?** Yes, choose *ARDOP (ardopcf)* as the modem in an HF
profile. It is experimental; see [Modems](Modems).

**Does Maclink update itself?** It tells you about a new version (once a day,
GitHub Releases) and opens the download; you replace the app in Applications.
See [Notifications and updates](Notifications-and-Updates).

**Does Maclink send anything besides Winlink traffic?** Only the daily update
check to GitHub (can be turned off), the gateway list download from
winlink.org via Pat when you ask for it, and the account check with Winlink
when you sign in.

**The radio receives, but the modem shows −120 dBFS.** The radio does not send
audio to USB in data mode — FT-710: use a digital-mode preset with rear USB
audio. See [Troubleshooting](Troubleshooting).
