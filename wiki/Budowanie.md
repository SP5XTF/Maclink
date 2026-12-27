# Budowanie

Wymagania: Xcode lub Command Line Tools, Rust (`cargo`), Go 1.26+ oraz z Homebrew
`brew install gcc qt cmake` (gfortran do VOACAP, Qt i CMake do Data2G).

```sh
./build-app.sh     # buduje build/Maclink.app i build/Maclink-<wersja>.dmg, otwiera aplikację
./build-dmg.sh     # to samo bez otwierania; podpis Developer ID i notaryzacja, jeśli ustawione
swift test         # testy jednostkowe
```

Skrypt pobiera i buduje przypięte wersje:

| Składnik | Wersja | Miejsce |
|---|---|---|
| Pat | v1.0.1 + `pat-patches/` | `~/src/pat` |
| XaraNext | 1.0.0 (commit 414e4f3) + `xara-patches/` | `~/xaranext` |
| Hamlib | 4.7.2 (sprawdzana suma SHA-256) | `~/src/hamlib-4.7.2` |
| VOACAP (voacapl) | 0.7.5 (commit c12a98b) | `~/src/voacapl` |
| Mercury | v1.9.24 (commit 1b13fab) | `~/src/mercury` |
| ION-HF | v0.1.0-alpha.6 (commit 3c20228) | `~/src/ion-hf` |
| Data2G | v0.5.1 (commit dc9a95a) | `~/src/Data2G` |
| ARDOP (ardopcf) | 1.0.4.1.3 (commit 96dec85) + `ardop-macos/` | `~/src/ardop` |
| miniaudio | 0.11.22 (dla ardopcf) | `~/src/miniaudio` |

- **XaraNext** jest ustawiany na przypięty commit (`checkout -f`, lokalne
  zmiany w `~/xaranext` są odrzucane), potem nakładane są łatki
  z `xara-patches/`. Obecna łatka dodaje ścieżkę dźwięku AUHAL (używaną tylko
  wtedy, gdy AudioQueue nie działa) i sprawia, że PTT przez rigctld ponawia
  chwilowy błąd CAT, zamiast od razu zrywać połączenie.
- **Pat** jest tak samo ustawiany na przypiętą wersję (`checkout -f`, lokalne
  zmiany w `~/src/pat` są odrzucane) i dostaje łatkę z `pat-patches/`:
  w sesjach radio-only VARA i ARDOP dostają znak z `-T`.
- **ardopcf** sam nie obsługuje dźwięku na macOS: `ardop-macos/` zawiera
  `MacSound.c` (jego warstwa ALSA przeniesiona na miniaudio/CoreAudio) i małą
  nakładkę na miniaudio. PTT obsługuje Pat przez serwer CAT Maclinka.
- **VOACAP** jest w Fortranie: na komputerze, na którym budujesz, potrzebny
  jest `gfortran`. Biblioteki Fortrana są wkompilowane albo dołączone, więc
  użytkownik niczego nie instaluje.

Zmienne: `XARA_SRC`, `PAT_SRC`, `HAMLIB_SRC`, `VOACAP_SRC`, `MERCURY_SRC`,
`ION_SRC`, `DATA2G_SRC`, `ARDOP_SRC`, `MINIAUDIO_SRC` (foldery źródeł);
`GITHUB_REPO=właściciel/nazwa` (repozytorium do sprawdzania aktualizacji,
domyślnie z `git remote origin`, a bez niego `SP5XTF/Maclink`);
`WINLINK_KEY=<32 hex>` (klucz programu Winlink wbudowywany do aplikacji, patrz niżej);
`NO_OPEN=1` nie otwiera aplikacji; `NO_DMG=1` pomija `.dmg`.

## Klucz programu Winlink

Funkcja *zamów listę bramek przez radio* wymaga klucza usługi Winlink CMS Web
Services, wydawanego per program przez Winlink Development Team (taki sam, jaki
mają Pat i Winlink Express). Żeby trafił do `.dmg`, który budujesz i wgrywasz,
bez wrzucania go do repozytorium:

1. Wpisz klucz (32 znaki hex) do pliku `winlink-key.txt` obok `build-app.sh`
   (jest w `.gitignore`) albo podaj jako `WINLINK_KEY=<klucz>`.
2. `./build-dmg.sh` wczyta go i wbuduje do `Info.plist` aplikacji (nigdy do
   pliku źródłowego). Skrypt wypisze *Klucz Winlink: wbudowany w aplikację*.
3. Wgraj ten `.dmg` do wydania na GitHubie. Użytkownicy mają wtedy klucz bez
   wpisywania czegokolwiek; pole w Ustawieniach to tylko opcjonalne nadpisanie.

Uczciwe ograniczenie: klucz trafia do rozprowadzanego `.app` i da się go wyjąć
z pliku binarnego (dokładnie jak w Pat). To trzyma go poza publicznymi
**źródłami** i poza zasięgiem wzroku, ale to nie jest twardy sekret. Kopia
zbudowana bez klucza (np. szkic z CI albo czyjś fork) po prostu prosi
użytkownika o własny.

## Podpis i notaryzacja

Bez certyfikatu aplikacja ma podpis „ad hoc” i na innym Macu po pobraniu
blokuje ją Gatekeeper (użytkownik klika „Otwórz mimo to”). Z certyfikatem
Apple Developer ID:

```sh
xcrun notarytool store-credentials maclink --apple-id ... --team-id ...
DEVELOPER_ID="Developer ID Application: Imię Nazwisko (TEAMID)" \
NOTARY_PROFILE=maclink ./build-dmg.sh
```

## Wydania

1. Ustaw `VERSION="x.y.z"` w `build-app.sh`.
2. Dodaj na początku `CHANGELOG.md` sekcję `## x.y.z — RRRR-MM-DD`.
3. Zatwierdź zmiany, potem `git tag vx.y.z && git push origin main vx.y.z`.

Znacznik uruchamia `.github/workflows/release.yml` na macOS: sprawdza zgodność
znacznika, `VERSION` i sekcji w CHANGELOG, uruchamia `swift test`, buduje
`.dmg` z `GITHUB_REPO` ustawionym na repozytorium i tworzy **szkic** wydania
z opisem z CHANGELOG oraz plikami:

- `Maclink-x.y.z.dmg`
- `hamlib-4.7.2.tar.gz`, `mercury-source.tar.gz`, `data2g-source.tar.gz`
  (licencje GPL/LGPL i Data2G wymagają udostępnienia źródeł)

4. Sprawdź szkic na GitHubie i kliknij **Publish**. Tylko opublikowane wydania
   są proponowane użytkownikom przez [sprawdzanie aktualizacji](Powiadomienia-i-aktualizacje).

## Wiki

Strony wiki są w `wiki/` w głównym repozytorium. Wiki GitHub to osobne
repozytorium git: pierwszą stronę utwórz raz w przeglądarce, potem

```sh
git clone https://github.com/SP5XTF/Maclink.wiki.git
cp wiki/*.md Maclink.wiki/ && rm Maclink.wiki/README.md
cd Maclink.wiki && git add . && git commit -m "Wiki" && git push
```

## Kod

- `AppModel*.swift` — stan aplikacji; poczta, konto, radio, Hamlib, sesja
- `Settings.swift` — ustawienia i profile; `Hamlib.swift` — ustawienia rigctld
- `Modems.swift` — rodzaje modemów i ich wywołania; `AppModel+Radio.swift` — start modemu, CAT
- `Mailbox.swift` — pliki B2F Pat; `Account.swift` — pęk kluczy, konfiguracja Pat
- `ModemMonitor.swift`, `ModemTelemetry.swift`, `DriveLevelControl.swift` — wodospad, mierniki, wysterowanie
- `P2P.swift`, `Chat.swift`, `AutoConnect.swift` — P2P, czat, połączenia cykliczne
- `Notifications.swift`, `Updates.swift`, `Microphone.swift` — powiadomienia, aktualizacje, zgoda na mikrofon
- `Localization.swift`, `HelpContent.swift` — teksty PL/EN; teksty interfejsu
  pisze się jako `L("…")`, a `LocalizationTests` pilnuje tłumaczeń
