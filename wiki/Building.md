# Building

Requirements: Xcode or Command Line Tools, Rust (`cargo`), Go 1.26+, and from
Homebrew `brew install gcc qt cmake` (gfortran for VOACAP, Qt and CMake for Data2G).

```sh
./build-app.sh     # builds build/Maclink.app and build/Maclink-<version>.dmg, opens the app
./build-dmg.sh     # same without opening; Developer ID signing and notarization if set
swift test         # unit tests
```

The script fetches and builds pinned versions:

| Component | Version | Location |
|---|---|---|
| Pat | v1.0.1 + `pat-patches/` | `~/src/pat` |
| XaraNext | 1.0.0 (commit 414e4f3) + `xara-patches/` | `~/xaranext` |
| Hamlib | 4.7.2 (SHA-256 checked) | `~/src/hamlib-4.7.2` |
| VOACAP (voacapl) | 0.7.5 (commit c12a98b) | `~/src/voacapl` |
| Mercury | v1.9.24 (commit 1b13fab) | `~/src/mercury` |
| ION-HF | v0.1.0-alpha.6 (commit 3c20228) | `~/src/ion-hf` |
| Data2G | v0.5.1 (commit dc9a95a) | `~/src/Data2G` |
| ARDOP (ardopcf) | 1.0.4.1.3 (commit 96dec85) + `ardop-macos/` | `~/src/ardop` |
| miniaudio | 0.11.22 (for ardopcf) | `~/src/miniaudio` |

- **XaraNext** is checked out at the pinned commit (`checkout -f`, local changes
  in `~/xaranext` are discarded) and every patch in `xara-patches/` is applied.
  The current patch adds an AUHAL audio path (used only when AudioQueue fails) and makes rigctld PTT retry a transient CAT hiccup instead of aborting the call.
- **Pat** is likewise set to the pinned version (`checkout -f`, local changes in
  `~/src/pat` are discarded) and gets the patch from `pat-patches/`: in
  radio-only sessions VARA and ARDOP receive the callsign with `-T`.
- **ardopcf** has no macOS audio of its own: `ardop-macos/` contains
  `MacSound.c` (its ALSA layer moved to miniaudio/CoreAudio) and a small
  miniaudio wrapper. PTT is done by Pat through Maclink's CAT server.
- **VOACAP** is Fortran: the build machine needs `gfortran`. The Fortran runtime
  is linked statically or bundled, so users install nothing.

Variables: `XARA_SRC`, `PAT_SRC`, `HAMLIB_SRC`, `VOACAP_SRC`, `MERCURY_SRC`,
`ION_SRC`, `DATA2G_SRC`, `ARDOP_SRC`, `MINIAUDIO_SRC` (source folders);
`GITHUB_REPO=owner/name` (repository for update checks; default from
`git remote origin`, otherwise `SP5XTF/Maclink`);
`WINLINK_KEY=<32 hex>` (the Winlink program key baked into the build, see below);
`NO_OPEN=1` does not open the app; `NO_DMG=1` skips the `.dmg`.

## Winlink program key

The *request gateway list over the air* feature needs a Winlink CMS Web
Services key, issued per program by the Winlink Development Team (the same kind
Pat and Winlink Express carry). To put it into the `.dmg` you build and upload,
without ever committing it to the repository:

1. Put the 32-hex key in a file `winlink-key.txt` next to `build-app.sh`
   (it is in `.gitignore`), or pass it as `WINLINK_KEY=<key>`.
2. `./build-dmg.sh` reads it and bakes it into the app's generated `Info.plist`
   (never a source file). The script prints *Klucz Winlink: wbudowany w aplikację*.
3. Upload that `.dmg` to the GitHub release. Users then have the key without
   typing anything; the Settings field is only an optional override.

Honest limit: the key sits inside the distributed `.app` and can be extracted
from the binary (exactly like Pat's). This keeps it out of the public **source**
and out of casual view, but it is not a hard secret. A build made without a key
(e.g. the CI draft build, or anyone's fork) simply asks the user for one.

## Signing and notarization

Without a certificate the app is signed ad hoc and Gatekeeper blocks it on
other Macs after download (users click *Open Anyway*). With an Apple Developer ID:

```sh
xcrun notarytool store-credentials maclink --apple-id ... --team-id ...
DEVELOPER_ID="Developer ID Application: Name (TEAMID)" \
NOTARY_PROFILE=maclink ./build-dmg.sh
```

## Releases

1. Set `VERSION="x.y.z"` in `build-app.sh`.
2. Add a section `## x.y.z — YYYY-MM-DD` at the top of `CHANGELOG.md`.
3. Commit, then `git tag vx.y.z && git push origin main vx.y.z`.

The tag runs `.github/workflows/release.yml` on macOS: it checks that the tag,
`VERSION` and the changelog section match, runs `swift test`, builds the
`.dmg` with `GITHUB_REPO` set to the repository, and creates a **draft**
release with the changelog section as notes and these files:

- `Maclink-x.y.z.dmg`
- `hamlib-4.7.2.tar.gz`, `mercury-source.tar.gz`, `data2g-source.tar.gz`
  (the GPL/LGPL and Data2G licences require offering their source)

4. Check the draft on GitHub and **Publish** it. Only published releases are
   offered to users by the [update check](Notifications-and-Updates).

## Wiki

The wiki pages are in `wiki/` in the main repository. The GitHub wiki is a
separate git repository: create the first page once in the browser, then

```sh
git clone https://github.com/SP5XTF/Maclink.wiki.git
cp wiki/*.md Maclink.wiki/ && rm Maclink.wiki/README.md
cd Maclink.wiki && git add . && git commit -m "Wiki" && git push
```

## Code

- `AppModel*.swift` — app state; mail, account, radio, Hamlib, session
- `Settings.swift` — settings and radio profiles; `Hamlib.swift` — rigctld settings
- `Modems.swift` — modem kinds and their command lines; `AppModel+Radio.swift` — modem start, CAT
- `Mailbox.swift` — Pat's B2F files; `Account.swift` — keychain, Pat config
- `ModemMonitor.swift`, `ModemTelemetry.swift`, `DriveLevelControl.swift` — waterfall, meters, drive
- `P2P.swift`, `Chat.swift`, `AutoConnect.swift` — P2P, chat, scheduled connections
- `Notifications.swift`, `Updates.swift`, `Microphone.swift` — notifications, update check, microphone access
- `Localization.swift`, `HelpContent.swift` — Polish/English texts; UI text is
  written as `L("…")`, `LocalizationTests` checks every text has a translation
