# Troubleshooting

**No connection to the CAT server** — the control program must run with its
CAT server on, address and port must match the profile. FT-710 Control: also
enable *Allow PTT*.

**The modem quits right after starting** — usually the audio device (missing
or wrong) or microphone permission (System Settings → Privacy & Security →
Microphone).

**“audio loop stalled” / “capture (no audio): timed out” in the log, one short
transmit then nothing** — xara opened the sound card but gets no capture
samples, so its audio loop stalls and the safety watchdog drops PTT. Maclink
switches that device to the AUHAL audio path on the next try; you can also turn
on **Force AUHAL for modem audio** in Settings right away. If it still stalls,
check that the chosen input really is the radio and that no other app holds it.

**The modem hears nothing (VU −120 dBFS, empty waterfall)** — the modem gets
silence: the radio does not send its receive audio to USB. In data mode the
radio must route audio to the USB/rear socket: FT-710 — choose a digital-mode
preset (e.g. FT8) with rear USB audio; Icom — DATA MOD = USB and a sensible
USB AF OUTPUT level. Then check the receive meter in Band preview.

**The radio tunes and switches to DATA, then the connection ends at once and
“Connect” is back** — the modem stopped right after starting. Look at the Log:
usually an audio problem (see above and below).

**XaraNext: “AudioQueueStart: CoreAudio error -66681”** — CoreAudio could not
start the audio input. Check microphone access first (Maclink logs what macOS
says about it). Maclink's XaraNext then switches to AUHAL by itself and
remembers it for that sound device. `sudo killall coreaudiod` restarts the
macOS audio service if it got stuck.

**The sound card disappears and reappears in Audio MIDI Setup** — a USB-level
reconnect: try another cable or port, avoid unpowered hubs and USB-C adapters,
add ferrites if it happens while transmitting.

**ARDOP: “Your input signal is probably clipping”** — the radio's audio is too
loud: lower its USB/DATA output level (FT-710: the data output level menu)
until the message stops.

**A message stays in the Outbox** — Pat skips messages with an empty body
(“Empty body” in the log); Maclink marks them with an orange warning. Edit the
message and add text. In P2P only messages whose only recipient is the other
station are sent.

**"Address already in use" / modem ports in use** — another modem holds ports
8300/8301/8100 (ARDOP: 8515/8516). Maclink closes helpers left over by a previous run itself and
names any other program. Manual check:
`lsof -nP -iTCP:8300 -sTCP:LISTEN`, then quit it (e.g. `pkill -x xara`).

**Two audio devices with the same name** — the list shows the manufacturer and
Maclink stores the device identifier. It includes the USB socket: after moving
the cable to another socket, choose the device again.

**The radio did not switch mode** — Maclink refuses to transmit in the wrong
mode. Check the CAT program, or try [Hamlib](Hamlib).

**Hamlib: rigctld does not start** — another program holds the serial port, or
model/speed/CI-V address do not match the radio. See the HAMLIB lines in the Log.

**Several serial ports for one radio** — Icom USB radios (IC-705, IC-7300,
IC-9700) create two ports; CI-V is usually the first (`/dev/cu.usbserial-…20`).
With the Silicon Labs driver the same port also appears as
`/dev/cu.SLAB_USBtoUART` — use one name consistently.

**Channel always busy** — if the waterfall shows only noise, the modem takes
receiver noise for traffic: mute the radio's audio output when no signal
(squelch, *USB AF SQL* on Icom) or lower the audio level. A radio filter
narrower than the modem bandwidth (e.g. 600 Hz with 2300 Hz) has the same effect:
set the profile filter to *by modem bandwidth*.

**The gateway does not answer** — check propagation and band, full power
without ALC, try another gateway.

**Ports 8310/8311 in use** — Maclink relays Pat ↔ modem there; close the
program using them.

**Reporting a problem** — Log tab or Help menu → *Report for the Author…*:
describe the problem, save the file and send it. It contains the settings of the
active profile and the log of this and the previous run, without the password
and API key; station callsigns and message subjects may be in it. For audio
problems also enable Settings → Diagnostics, repeat, and add the files from
`~/Maclink-sesje`. Issues on GitHub are public: remove private data first.
