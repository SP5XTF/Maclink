# Maclink

**Winlink e-mail for macOS over HF and VHF radio.**
*[Polska wersja: README.pl.md](README.pl.md)*

Maclink is a native macOS app (SwiftUI, Apple silicon, macOS 13+) for Winlink
radio e-mail. It bundles everything it needs — [Pat](https://github.com/la5nta/pat)
for Winlink mail, the XaraNext VARA-compatible modem (plus the Mercury, ION-HF
and Data2G modems), [Hamlib](https://github.com/Hamlib/Hamlib) `rigctld` for
radio control and VOACAP for path predictions — so a user installs one `.dmg`
and only enters a Winlink account.

> Screenshots: see the [wiki](../../wiki).

<img width="1280" height="847" alt="Zrzut ekranu 2026-12-21 o 00 12 43" src="https://github.com/user-attachments/assets/12f73674-77e7-4868-986d-3fb35d652023" />
<img width="1728" height="1143" alt="Zrzut ekranu 2026-12-20 o 23 02 16" src="https://github.com/user-attachments/assets/4f3b8d8f-6049-4385-96aa-95e991ac01ea" />
<img width="1728" height="1143" alt="Zrzut ekranu 2026-12-20 o 23 02 20" src="https://github.com/user-attachments/assets/2e069712-0fb8-4659-a2eb-c4e9da95873f" />
<img width="1728" height="1143" alt="Zrzut ekranu 2026-12-20 o 23 02 25" src="https://github.com/user-attachments/assets/4a5bc991-a0af-4cc2-9311-18195633ba80" />
<img width="1728" height="1143" alt="Zrzut ekranu 2026-12-20 o 23 02 30" src="https://github.com/user-attachments/assets/2b647f98-640e-49de-8f82-71e3a8e34753" />
<img width="1728" height="1143" alt="Zrzut ekranu 2026-12-20 o 23 02 33" src="https://github.com/user-attachments/assets/75658205-d2c1-485e-9880-bee867abf84d" />
<img width="1728" height="1143" alt="Zrzut ekranu 2026-12-20 o 23 02 42" src="https://github.com/user-attachments/assets/4ba47572-54da-4595-b3ea-478271108be3" />
<img width="1728" height="1143" alt="Zrzut ekranu 2026-12-20 o 23 02 45" src="https://github.com/user-attachments/assets/51523381-246d-4f53-825f-43097b9da524" />
<img width="1728" height="1143" alt="Zrzut ekranu 2026-12-20 o 23 02 49" src="https://github.com/user-attachments/assets/8dd50610-0f00-4e19-ac23-9ef7e6b90c3c" />
<img width="1728" height="1143" alt="Zrzut ekranu 2026-12-20 o 23 02 52" src="https://github.com/user-attachments/assets/bb8b4301-9406-47fd-ab1c-cee5f8408ac9" />
<img width="1728" height="1143" alt="Zrzut ekranu 2026-12-20 o 23 02 55" src="https://github.com/user-attachments/assets/2a814c37-33bd-4d99-90de-63757444775a" />
<img width="1728" height="1143" alt="Zrzut ekranu 2026-12-20 o 23 02 59" src="https://github.com/user-attachments/assets/789ee7b1-54a7-49e5-8f4e-73552ec48409" />
<img width="1728" height="1143" alt="Zrzut ekranu 2026-12-20 o 23 03 03" src="https://github.com/user-attachments/assets/acd2c192-7ac4-4e54-8371-2ae0acf7cb6d" />
<img width="1280" height="847" alt="Zrzut ekranu 2026-12-21 o 00 12 43" src="https://github.com/user-attachments/assets/12f73674-77e7-4868-986d-3fb35d652023" />



## Features

- Inbox, Outbox, Sent and Archive; compose, reply, attachments
- Contacts with address suggestions, favourite stations, connection history
- Mail search and sorting, your own folders, position reports
- Winlink account: sign in, create a new account, update the stored password,
  password-recovery e-mail (password kept in the macOS keychain)
- Radio profiles: several radios, each with its own CAT control, sound card,
  PTT method and link type (VARA HF or VARA FM)
- Modems: XaraNext (VARA compatible), ARDOP (ardopcf, ported to macOS), Mercury, ION-HF and
  Data2G (gateways of the same modem; Mercury, ION-HF, Data2G and ARDOP are experimental)
- Radio control through an external CAT server (e.g. CAT Share in FT-710
  Control) or the built-in Hamlib `rigctld` (300+ radio models, serial port)
- RMS gateway list with frequencies, distance, bearing and VOACAP path quality,
  a map, sorting and search, and a default station per profile
- Gateway list over the air (Winlink INQUIRY; release builds carry a built-in program key, or enter your own)
- FM channel set completely after tuning: simplex by default, or repeater
  shift and CTCSS tone per station
- One-click connection: tuning, modem, mail exchange, disconnect
- Scheduled connections to favourite stations (every 15 min … 24 h)
- Radio-only (Winlink Hybrid) and peer-to-peer (P2P) connections, incoming P2P listening
- Keyboard chat station-to-station over VARA (Maclink ↔ Maclink or a plain-text VARA terminal)
- New-mail notifications and unread count on the Dock icon
- Update notifications: once a day Maclink checks GitHub Releases and offers
  the new version (what's new, download, skip)
- Modem window: waterfall with the signal passband, RX/TX level meters, S/N,
  AFC — plus a band preview without connecting, a test tone and a drive slider
  with a transmit meter and ALC read from the radio
- Live status: link speed, bytes sent/received, current message progress
- Internet (telnet) connection to the Winlink CMS
- Built-in help, user interface in English and Polish
- Log, a ready-to-send problem report, and optional per-session diagnostics (report, modem log, recording)

## Tested on air

| Radio | Control | Mode | Result |
|---|---|---|---|
| Yaesu FT-710 | FT-710 Control (CAT Share) | VARA HF 500/2300 | ✅ |
| Icom IC-706MKIIG | external CAT program, PTT via RTS | VARA FM narrow, 2 m | ✅ |
| Icom IC-9700 (tester) | built-in Hamlib, PTT via CAT | VARA FM narrow, 2 m | ✅ with “connect without waiting” |
| Yaesu FT-710 (tester) | built-in Hamlib, PTT via CAT | VARA HF | ✅ with a digital-mode preset (audio over USB) |
| Maclink ↔ Maclink | — | P2P over VARA FM | ✅ |

Other Hamlib-supported radios should work but have not been tested yet.
Reports are welcome in [Issues](../../issues).

## Installing

1. Download `Maclink-<version>.dmg` from [Releases](https://github.com/SP5XTF/Maclink/releases) and drag
   Maclink to Applications.
2. On first launch enter your callsign, locator and Winlink password, or
   create a new account.
3. Set up the radio profile (Settings → Radio profile / Radio).
4. Pick an RMS station and click **Connect**.

Builds that are not notarized are blocked by Gatekeeper after download: allow
the app in System Settings → Privacy & Security → *Open Anyway*.

**Updating.** Maclink tells you when a new version is published (it can be
turned off in Settings → Notifications; manual check: Maclink menu → *Check for
Updates…*). Download the new `.dmg` and drag Maclink to Applications, replacing
the old one. Settings, password and mail are kept.

Full documentation: **[wiki](../../wiki)**.

## Building

Requirements: Xcode or Command Line Tools, Rust (`cargo`), Go 1.26+, and from
Homebrew `brew install gcc qt cmake` (gfortran for VOACAP, Qt and CMake for Data2G).

```sh
./build-app.sh     # builds build/Maclink.app and build/Maclink-<version>.dmg, opens the app
./build-dmg.sh     # same without opening, with Developer ID signing and notarization if set
swift test         # unit tests
```

The script downloads and builds pinned versions: Pat v1.0.1, XaraNext 1.0.0,
Hamlib 4.7.2 (checksum verified), VOACAP (voacapl 0.7.5), Mercury v1.9.24,
ION-HF v0.1.0-alpha.6 and Data2G v0.5.1, ARDOP ardopcf 1.0.4.1.3 (with the macOS audio layer from `ardop-macos/`). Users of the `.dmg` need none of these
tools. XaraNext gets Maclink's patch from `xara-patches/` (an AUHAL audio path,
used when the standard one fails or when forced in Settings, and a PTT retry after
a CAT error), and Pat the one from `pat-patches/` (the `-T` callsign in radio-only sessions). Signing with a Developer ID and
notarization are optional, see [Building](../../wiki/Building).

**Releasing.** Set `VERSION` in `build-app.sh`, add a `## <version> — <date>`
section to `CHANGELOG.md`, push a tag `v<version>`. GitHub Actions
(`.github/workflows/release.yml`) runs the tests, builds the `.dmg` with the
repository name built in (for update checks) and creates a **draft** release
with the changelog section and the source archives. Publishing the draft is
what makes installed copies offer the update. Local builds take the repository
from `git remote origin` (default `SP5XTF/Maclink`), or from `GITHUB_REPO=owner/name ./build-app.sh`.

## How it works

- Maclink keeps its own Pat configuration
  (`~/Library/Application Support/Maclink/pat-config.json`, mode 0600) and
  does not touch a standalone Pat installation. The mailbox is Pat's default
  one, so both see the same messages.
- The password is never written to that file: Pat receives it from the
  keychain in the `PAT_SECURELOGINPASSWORD` environment variable.
- The modem runs only during a session or band preview. Pat talks to it
  through a Maclink relay (ports 8310/8311 → 8300/8301) that counts bytes.
  The waterfall and meters come from the modem's read-only web interface.
- With Hamlib, Maclink starts `rigctld` only for the duration of a session
  and frees the serial port afterwards.
- The update check is a single anonymous request to the GitHub API
  (`/repos/SP5XTF/Maclink/releases/latest`) once a day; nothing else leaves
  the Mac apart from Winlink traffic.

## Limitations

- Winlink carries ISO-8859-1 text: letters outside it (e.g. Polish ą, ę, ł)
  are replaced with plain letters when sending.
- VARA HF 4.9.3 and VARA FM 4.4.3 (20 November 2026) withdrew the keying
  change planned for 1 January 2027; Maclink stays on the current keying.
  Compatibility depends on the VARA author and may change in the future.
- Apple silicon only.

## Author

Maclink is written by **Tomasz SP5XTF**.

Thanks to **Tomasz SP5BOM** for support, testing and ideas in developing the app.

## Disclaimer

Maclink is an independent project, not affiliated with or endorsed by the
Winlink Development Team or by EA5HVK, the author of VARA. *Winlink* and
*VARA* are names of their respective owners and are used here only to describe
compatibility. XaraNext is an independent, VARA-compatible modem developed by
third parties. Use it in accordance with your licence and local regulations.

## License

Maclink is released under the [MIT License](LICENSE). Bundled components keep
their own licenses (copies are in `Maclink.app/Contents/Resources`; versions and
sources in [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md)):

- Pat — MIT
- Mercury (Rhizomatica) — GPL-3
- ION-HF (N0JLF) — Apache-2.0
- Data2G (AA2IL) — Artistic License 2.0 with the embedding exception
- Qt 6 (Core, Network; used by Data2G) — LGPL-3
- XaraNext / xara — MIT, Copyright (c) 2026 x0rro
- ARDOP (ardopcf) — MIT; miniaudio — public domain / MIT-0
- Hamlib — LGPL (library) and GPL (`rigctld`)
- VOACAP (voacapl) — public domain (U.S. Government work); GNU Fortran runtime —
  GPL-3 with the GCC Runtime Library Exception

Source archives of Hamlib, Mercury and Data2G are attached to every release.
