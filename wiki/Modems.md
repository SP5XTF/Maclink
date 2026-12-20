# Modems

The modem is chosen per [radio profile](Radio-Profiles) (Settings → Radio
profile → *Modem*). All modems are inside the app; each one connects only to
gateways that run the same modem, and the [RMS stations](RMS-Stations) list
shows those gateways for the current profile.

| Modem | Link | Gateways | Status |
|---|---|---|---|
| **XaraNext (VARA)** | VARA HF 500 / 2300 / 2750 Hz, VARA FM narrow / wide | VARA HF and VARA FM | main modem, tested on air |
| **ARDOP (ardopcf)** | ARDOP 200 / 500 / 1000 / 2000 Hz, HF | ARDOP | experimental |
| **Mercury** | HF | Mercury (service code MERCURY) | experimental |
| **ION-HF** | HF | ION-HF (service code IONHF) | experimental, alpha |
| **Data2G** | HF | Data2G (service code DATA2G) | experimental |

## XaraNext (VARA compatible)

An independent modem compatible with VARA HF and VARA FM (based on *xara*,
MIT licence). It is not VARA and is not affiliated with EA5HVK. Settings:
bandwidth (HF), narrow/wide (FM), drive level, PTT lead/tail, TX buffer.
The waterfall, meters, test tone and drive slider are in the
[Modem window](Modem-Window). [Chat](Chat) and [P2P](P2P-and-Radio-only) work
with XaraNext.

Audio: XaraNext uses CoreAudio *AudioQueue*. If AudioQueue cannot start on a
Mac (error −66681), Maclink's build switches it to *AUHAL* automatically and
remembers that for the sound device.

## ARDOP (ardopcf)

A free, open HF modem. Maclink bundles **ardopcf 1.0.4.1.3** with its own macOS
audio layer (ardopcf has no macOS sound support of its own). Choose the
bandwidth: 200, 500, 1000 or 2000 Hz.

- **PTT:** with *CAT* Pat keys the radio through Maclink's CAT server (built-in
  Hamlib `rigctld` or an external rigctld-compatible server such as CAT2RIG);
  with *VOX* the radio does it.
- **Drive level** from the profile goes to ardopcf as `DRIVELEVEL`.
- The Modem tab shows the **ardopcf web interface** (waterfall and state).
- ARDOP logs “Your input signal is probably clipping” when the radio's audio
  is too loud — lower the radio's USB/DATA output level.
- Chat is not available with ARDOP.

## Mercury, ION-HF, Data2G

Gateways of these modems are rare (examples: YO4CIL-3 Mercury, YO4CIL-6
ION-HF, YO4CIL-5 Data2G). They are bundled for experiments:

- **Mercury** (Rhizomatica, GPL-3). PTT through a CAT server needs the full
  rigctld protocol (the built-in Hamlib provides it). No waterfall in Maclink.
- **ION-HF** (N0JLF, alpha). Opens its own small window with a waterfall
  during a connection; Maclink passes it the radio, sound cards and PTT.
- **Data2G** (AA2IL). Runs without its own window, picks sound cards by name
  (or index when names repeat), PTT through the CAT server or VOX.

## Which one to use

For everyday Winlink use **XaraNext**: VARA gateways are by far the most
common. Use ARDOP where there are ARDOP gateways nearby or for open-protocol
experiments.
