# Chat

The **Chat** tab is a keyboard conversation with another station over VARA
(a profile with the XaraNext modem).

1. Optionally enter the VFO (dial) frequency — Maclink tunes the radio.
   Leave it empty to stay on the current frequency.
2. **Turn chat on.** The modem starts and listens; anyone can call you now.
3. Enter a callsign and click **Call** — or wait to be called.
4. Type and press **Enter** (or ⌘↩) to send. Your messages are on the right,
   the other station's on the left, connect/disconnect notes in the middle.
5. **Disconnect** ends the link; listening resumes by itself.
   **Turn chat off** stops the modem and frees the radio.

- The other station can be Maclink or a plain-text VARA terminal: chat text
  is UTF-8, one line per message, ending with CR.
- Conversations are kept per station on disk; the list on the left switches
  between them, the right-click menu calls a station again or deletes its
  conversation.
- While Maclink is in the background a macOS notification shows a new
  connection and new messages.
- The busy-channel check applies to calling; with *Connect without waiting for
  a clear channel* in the profile it is skipped.
- While chat is on, mail sessions, P2P listening and scheduled connections
  wait — chat holds the radio and the modem.

**Limits:** not compatible with VarAC (its protocol is closed). Not available
with ARDOP. A station that calls you with Pat (Winlink/P2P mail) is not a chat
partner — use the P2P tab for mail.
