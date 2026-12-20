# P2P and radio-only

## Radio-only (Winlink Hybrid)

Above the gateway list switch **Winlink (CMS)** to **Radio-only (Hybrid)**.
Mail then travels through the Hybrid network of gateways over the radio,
without internet at the gateway — useful when the internet is down.

- Works only with gateways that are part of the Hybrid network.
- The callsign must have no SSID (Pat adds `-T` itself).
- For a single radio-only connection use the station menu → *Connect
  radio-only (Hybrid)*; the switch keeps the setting for all connections.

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
