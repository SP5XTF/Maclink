# Modem window

The **Modem** tab shows what the modem hears.

- **Waterfall** of the audio band (HF 0–3 kHz; FM cropped to the useful part)
  with the VARA signal passband marked. Contrast follows the noise in the
  passband. Rows recorded while transmitting are drawn dimmed grey with a red
  edge marker and do not affect the receive contrast.
- **Receive meter** (dBFS): keep band noise in green, strong signals out of
  red. *CLIPPING* means samples were cut off.
- **Transmit meter**: with the drive setting, aim for full power without ALC.
- **Drive slider** (−40…0 dB): a slider on top of the transmit level meter,
  with the value in dB and an **ALC** meter read from the radio over CAT
  (`l ALC`) while transmitting (grey when the radio or CAT server does not
  report ALC). Changes apply to a running modem at once and are saved in the
  profile; the arrow keys change it by 1 dB. The same control is in Settings.
- **S/N**, **AFC** (frequency offset corrected), **retries**, **buffer**, **drive**.

- **Throughput chart**: modem speed over the last three minutes.
- **Gauges** VU, AFC and S/N, and **frame lamps** DATA, ACK, NACK, REQ, IDLE,
  BREAK, QRT (green = received, orange = sent).
- **Waterfall colours**: green (classic modem look, red passband edges) or colour.

**Test tone** (during band preview): the radio transmits a tone from the modem
for up to 20 s — check power, ALC and that audio reaches the right radio;
adjust drive with the slider. A bare carrier means audio goes to another sound card
or the radio takes modulation from another input (Icom: DATA MOD = USB).

**Band preview** starts the modem alone, without connecting: see whether the
channel is free and set levels before a session.

With **ARDOP** the tab shows the ardopcf web interface (its own waterfall and
state) instead; Mercury, ION-HF and Data2G have no waterfall in Maclink
(ION-HF opens its own window). See [Modems](Modems).

The status bar also shows **SWR** read from the radio while transmitting, if
the radio and CAT server report it.

On FM the picture differs from HF: with the squelch open you see receiver
noise rising towards higher frequencies; a VARA FM station quiets it and shows
as an even block.
