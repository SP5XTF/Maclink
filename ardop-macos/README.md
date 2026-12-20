# ardopcf for macOS (Maclink)

ardopcf (https://github.com/pflarue/ardop) has audio only for Linux (ALSA) and
Windows. These files add macOS audio; the rest of ardopcf is used unchanged.

- `MacSound.c` – `src/linux/ALSASound.c` from ardopcf 1.0.4.1.3 with the ALSA part
  replaced by calls to `mac_audio.c` (GPIO code only on Linux).
- `mac_audio.c`, `mac_audio.h` – capture and playback through miniaudio (CoreAudio),
  ring buffers between the audio thread and ardopcf's polling loop. Devices by
  name (exact, then part of the name) or by number in the CoreAudio list.

Both devices run continuously; after each transmission the captured audio of our
own signal is discarded. PTT: ardopcf reports `PTT TRUE/FALSE` to the host (Pat),
which keys the radio through rigctld.

`build-app.sh` copies these files and `miniaudio.h` into `src/darwin/` of the ardopcf
checkout and builds with clang. License: MIT, like ardopcf.
