# P2P and radio-only

## Radio-only (Winlink Hybrid)

Above the gateway list switch **Winlink (CMS)** to **Radio-only (Hybrid)**.
Mail then travels through the Hybrid network of gateways over the radio,
without internet at the gateway — useful when the internet is down.

- Works only with gateways that are part of the Hybrid network.
- The callsign must have no SSID: in such a session the modem calls as
  `CALL-T`, which is how the gateway recognizes radio-only. Up to 1.11.9 the
  modem did not get the `-T`, so radio-only sessions ran as ordinary ones.
- For a single radio-only connection use the station menu → *Connect
  radio-only (Hybrid)*; the switch keeps the setting for all connections.

### Message pickup stations (MPS)

In the Hybrid network mail for you waits at your *Message Pickup Stations*
(Winlink Express: *Hybrid Network Parameters*). Open **MPS and echo…** above
the gateway list (shown with Radio-only) or **Settings → Winlink account →
Pickup stations (MPS) and echo test…**, add 2 (3 at most) gateways you can
reliably reach and click **Save in Winlink**. Saving needs the internet, and
the gateways learn about it within about a day.

### Echo test

Checks transmit, receive and the whole radio-only path without a second station.

1. Set your MPS at least a day earlier.
2. In the same window enter a Hybrid gateway callsign and click **Prepare echo
   test**. A message with the subject `/ping/` appears in the Outbox.
3. Connect **radio-only** to any Hybrid gateway.
4. Some time later connect radio-only to your own MPS. The “Echo from…” reply,
   with the path the message took, lands in the Inbox.

The test is never sent in an ordinary Winlink session or over the internet.
Other mail in the Outbox goes out in any session, radio-only included.

## P2P (station to station)

The **P2P** tab exchanges mail directly with another station, without a gateway
or internet. The other station must be listening for P2P (Maclink, Pat or
Winlink Express) on the same frequency with the same modem.

**Connect to another station:** enter the callsign and the VFO (dial)
frequency; the current radio profile and modem are used. Only messages whose
**only** recipient is that station are sent; mail for anyone else waits for a
normal Winlink connection. The tab shows how many such messages are waiting.

**Listen for incoming connections:** Maclink tunes the radio (if a frequency
is given), starts the modem and waits. Every incoming session appears in the
log and in the connection history, received mail lands in the Inbox and a
notification is shown. A gateway connection started by you pauses listening and
resumes it afterwards; scheduled connections are skipped while listening.

**P2P only** in the compose window marks a message so it is never sent
through the Winlink server — only in a P2P session with its recipient.

Tips:
- both stations need the same modem and bandwidth (e.g. VARA FM narrow);
- agree on a frequency first; check the waterfall for a free channel;
- a message must have a body (Pat skips empty messages).

Tested: Maclink ↔ Maclink over VARA FM.
