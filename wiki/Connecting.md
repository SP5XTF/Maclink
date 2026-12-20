# Connecting

**Connect** tunes the radio, starts the modem, calls the gateway and exchanges
mail (sends the Outbox, receives new messages). While connected the button
turns into **Disconnect**, which ends the link properly. Afterwards the modem
stops and the sound card is free again.

## Status bar
- gateway and connection time
- modem speed, e.g. `⇡ 88 bit/s · P4` (arrow = TX/RX, P = modulation level)
- bytes sent ↑ / received ↓
- current message and progress
- PTT, busy and connected lamps, S/N, profile and radio frequency/mode

## Choosing a band (rough guide)
- daytime, 300–600 km: 40 m · evening/night up to ~800 km: 80 m
- over 1000 km: 30 m, 20 m and up · VHF: VARA FM on 2 m / 70 cm

## Position report
**Position report** (toolbar) puts your position — typed, from the locator or
from macOS Location Services — and a comment into the Outbox; it is sent with
the next connection.

## Internet
**Telnet (internet)** exchanges mail with the Winlink CMS over telnet, without the
radio — handy to check the account and mail.

If the modem reports the end of the link but Pat does not quit, Maclink ends
the session itself after about 12 seconds.

## More ways to connect

- [P2P and radio-only](P2P-and-Radio-only) — station to station, and the Hybrid network without internet
- [Chat](Chat) — keyboard conversation over VARA
- [Scheduled connections](Scheduled-Connections) — automatic connections to favourite stations
- [RMS stations](RMS-Stations) — gateway list, VOACAP, map, gateway list over the air, favourites and history

## Before transmitting

Maclink checks the channel before calling (the modem's busy detector). The
profile option *Connect without waiting for a clear channel* skips this — use
it only when the radio's audio makes the detector see a busy channel all the
time, and look at the waterfall first. Maclink refuses to transmit if the
radio is not in the profile's mode after tuning.
