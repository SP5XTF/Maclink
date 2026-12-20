# Hamlib (built-in CAT)

With **CAT control → Hamlib (built-in)** Maclink controls the radio itself
through the serial port, using Hamlib 4.7.2 `rigctld` bundled in the app.

| Field | Notes |
|---|---|
| Radio model | searchable list of 300+ models (`rigctld -l`) |
| Serial port | `/dev/cu.*`, refresh after plugging the radio in |
| Speed | must match the radio's CAT menu |
| CI-V address | Icom only, hex (e.g. `58` for IC-706MKIIG); empty = model default |
| PTT in Hamlib | CAT, RTS, DTR or none; optional separate PTT port |
| Extra parameters | passed as `-C`, e.g. `serial_handshake=None` |

`rigctld` runs only during a session or a manual radio reading; the serial
port is free otherwise. It must not be used by another program at that time.
Messages from `rigctld` appear in the Log marked **HAMLIB**.

Presets: FT-710 = model 1049, 38400 baud, PTT CAT; IC-706MKIIG = model 3011,
9600 baud, CI-V 58, PTT RTS. Profiles still default to an external server.

If no built-in `rigctld` is present, Maclink uses one from Homebrew
(`brew install hamlib`).
