# Maclink: opis projektu dla osoby lub agenta przejmującego pracę

Stan na wersję 1.12.2 (27 grudnia 2026). Ten plik nie zawiera kluczy ani danych testerów i może być w publicznym repozytorium.

## 1. Co to jest

Program pocztowy Winlink dla macOS: odbiera i wysyła pocztę przez radio (KF i UKF) albo internet, bez Windows i bez programu VARA. Repozytorium: `SP5XTF/Maclink`, licencja MIT, identyfikator `pl.sp5xtf.maclink`. Interfejs po polsku i angielsku.

Funkcje: poczta z folderami i załącznikami, lista bramek RMS z mapą i prognozą VOACAP, ulubione, profile radiowe, podgląd pasma z wodospadem i tonem próbnym, P2P i radio-only, czat, połączenia cykliczne, historia połączeń, pozycja, powiadomienia, sprawdzanie aktualizacji.

## 2. Jak to działa

Maclink sam nie moduluje sygnału ani nie realizuje protokołu Winlink. Uruchamia gotowe programy jako procesy potomne i czyta ich wyjście.

```
Maclink ── Pat ── przekaźnik 8310/8311 ── modem 8300/8301 ── karta dźwiękowa ── radio
   │                                         │
   └──────── rigctld (CAT) ◄──── PTT ─────────┘
```

| Program | Wersja | Rola |
|---|---|---|
| Pat | v1.0.1 + `pat-patches/` | poczta i protokół Winlink |
| XaraNext (`xara`) | 1.0.0, commit 414e4f3 + `xara-patches/` | modem zgodny z VARA HF i FM, podstawowy |
| Hamlib `rigctld` | 4.7.2 | sterowanie radiem |
| Mercury | v1.9.24 | modem KF, eksperymentalny |
| ION-HF | v0.1.0-alpha.6 | modem KF, eksperymentalny, własne okno |
| Data2G | v0.5.1 | modem KF, eksperymentalny |
| ARDOP (`ardopcf`) | 1.0.4.1.3 + `ardop-macos/` | modem KF, port dźwięku na macOS jest nasz |
| VOACAP (`voacapl`) | 0.7.5 | prognoza propagacji |

Porty lokalne:

- Modem: 8300 (polecenia), 8301 (dane), 8100 (KISS). ARDOP: 8515 i 8516, jego strona WWW 8514.
- Pat łączy się z przekaźnikiem 8310/8311 (`TrafficProxy.swift`), który liczy bajty i przekazuje do modemu.
- Wbudowany `rigctld` dostaje losowy wolny port. Zewnętrzny serwer CAT ma port z profilu, np. 4532 lub 4599.

### Przebieg połączenia radiowego

`AppModel+Session.swift`, `runRadioSession`:

1. Zatrzymanie poprzedniego Pat i modemu.
2. Ustawienie radia przez CAT: najpierw częstotliwość, potem tryb, potem odczyt kontrolny. Zły tryb lub włączony SPLIT przerywa sesję.
3. Sprawdzenie portów, start modemu, 3 s przerwy.
4. Start przekaźnika, zapis konfiguracji Pat, `pat connect …`.
5. Czekanie na koniec Pat. Gdy modem jest rozłączony od ponad 12 s, a Pat nadal działa, Maclink kończy go sam.
6. Zamknięcie modemu, odczyt radia, zwolnienie portu CAT, wpis w historii i raport.

### Dane na dysku

| Co | Gdzie |
|---|---|
| Ustawienia i profile | `UserDefaults`, JSON (`Settings.swift`) |
| Hasło Winlink | pęk kluczy, do Pat przez `PAT_SECURELOGINPASSWORD` |
| Konfiguracja Pat | `~/Library/Application Support/Maclink/pat-config.json` |
| Skrzynka | `~/Library/Application Support/pat/mailbox/<znak>` |
| Raporty sesji (po włączeniu diagnostyki) | `~/Maclink-sesje` |

## 3. Mapa kodu (`Sources/Maclink`)

| Temat | Pliki |
|---|---|
| Rdzeń, log | `AppModel.swift`, `MaclinkApp.swift`, `ContentView.swift` |
| Radio, modem, Pat, przekaźniki | `AppModel+Radio.swift`, `Modems.swift`, `ProcessRunner.swift`, `ProcessCleanup.swift`, `TrafficProxy.swift` |
| Sesje i raporty | `AppModel+Session.swift`, `Diagnostics.swift` |
| CAT | `RigctlClient.swift`, `Hamlib.swift`, `HamlibModels.swift`, `AppModel+Hamlib.swift`, `FMChannel.swift` |
| Dźwięk | `AudioDevices.swift`, `AudioSelection.swift`, `Microphone.swift` (też `XaraCapture`, czyli AUHAL) |
| Stan i okno modemu | `ModemStatus.swift`, `ModemTelemetry.swift`, `ModemMonitor.swift`, `ModemMonitorView.swift`, `DriveLevelControl.swift` |
| Poczta | `Mailbox.swift`, `AppModel+Mail.swift`, `MailViews.swift` |
| Konto | `Account.swift`, `AppModel+Account.swift`, `AccountViews.swift` |
| Bramki | `Station*.swift`, `WinlinkChannels.swift` (lista zamawiana przez radio) |
| P2P, czat, harmonogram | `P2P.swift`, `Chat.swift`, `AutoConnect.swift` i ich widoki |
| Historia, ulubione | `Records.swift`, `AppModel+Records.swift` |
| Teksty | `Localization.swift`, `HelpContent.swift` |
| Aktualizacje | `Updates.swift` |

Testy są w `Tests/MaclinkTests` (143 funkcje testowe w 22 plikach).

## 4. Decyzje, których nie należy odwracać bez powodu

- **Programy pomocnicze jako procesy.** Pat i modemy da się wymieniać osobno, a komponenty na GPL pozostają osobnymi programami.
- **XaraNext zamiast wcześniejszego forka.** Pierwszy próbowany modem gubił na macOS próbki przy nadawaniu.
- **`--waveform legacy`.** Zapowiadana na 2027 rok zmiana w VARA została wycofana w VARA HF 4.9.3 i FM 4.4.3, więc obowiązuje dotychczasowa postać sygnału.
- **AUHAL jako druga ścieżka dźwięku.** Domyślnie AudioQueue. AUHAL włącza się po błędzie, jest pamiętany dla karty albo wymuszany w Ustawieniach (`forceAUHALAudio`). Modem dostaje `XARA_COREAUDIO_CAPTURE=hal` i `XARA_COREAUDIO_PLAYBACK=hal`.
- **ALC i SWR czytane tylko w podglądzie pasma.** W trakcie sesji odczyty zderzały się z PTT na szynie CI-V Icomów.
- **Cała operacja CAT w jednym połączeniu TCP z ponowieniami.** Zewnętrzne serwery CAT źle znoszą wiele krótkich połączeń.
- **Zamknięcie okna kończy program.** PTT i port szeregowy muszą zostać zwolnione.
- **Połączenia cykliczne mają osobną zakładkę.**
- **ARDOP bez AX.25.**
- **Klucz Winlink wbudowuje autor przy budowaniu `.dmg`.** Klucz w gotowym programie da się z niego wydobyć, tak samo jak w innych programach. Kopie z GitHub Actions klucza nie mają.

## 5. Pułapki już raz opłacone

**Swift i SwiftUI**
- `\r\n` jest jednym `Character`, więc `split(separator: "\n")` nie dzieli odpowiedzi CAT.
- Tekst o zmiennej wysokości nad `Table` oraz `Toggle` w komórkach `Table` wywoływały pętlę układu i pusty ekran Ulubionych.
- Zmiana `@Published` w trakcie odświeżania widoku daje ostrzeżenia i gubi odświeżenia.
- Kolejność inicjalizacji w `AppModel` ma znaczenie.

**Pat**
- Powodzenie `compose` poznaje się po tekście „Message posted”, nie po kodzie wyjścia.
- Potrzebuje otwartego stdin (pyta przy zajętym kanale). Przerwanie: `a` i nowy wiersz.
- Odrzuca wiadomości z pustą treścią.
- Poczta Winlink to ISO-8859-1: polskie litery spoza zestawu są zamieniane.

**Modem i dźwięk**
- WebSocket wodospadu trzeba zamknąć przed zatrzymaniem modemu, inaczej modem kończy się kilka sekund.
- Dwie karty o tej samej nazwie rozróżnia dopiero UID.
- Zajętość portu sprawdzaj próbą połączenia, nie `bind` (TIME_WAIT).
- Data2G musi używać miniaudio, nie Qt Multimedia.
- IC-9700 podaje MAIN i SUB na lewym i prawym kanale USB.

**CAT**
- Kanał FM: różne radia przyjmują różne formy wyłączenia przesunięcia, stąd kolejne próby `R None`, `R 0`, `R =`, `R OFF` i `O 0`.
- Icomy z USB mają dwa porty szeregowe; CI-V jest zwykle na pierwszym.
- Radio-only nie działa ze znakiem z SSID.
- Pat 1.0.1 (i 1.1.0) dopisuje „-T” tylko do adresu połączenia, a VARA i ARDOP biorą znak przy otwarciu modemu. Bez łatki z `pat-patches/` bramka nie wie, że sesja jest radio-only.
- Pat wysyła wszystko z „Do wysłania” w każdej sesji. Test echo (`/ping/`) jest więc odkładany do `maclink-echo` na czas sesji innych niż radio-only.
- `M <tryb> 0` w rigctld to „zwykły” filtr radia: w FT-710 w DATA-U 600 Hz. `-1` zostawia filtr bez zmian.
- Filtr radia węższy niż pasmo modemu (symulacja: 600 i 1200 Hz przy VARA 2300 i 2750) sprawia, że detektor XaraNext stale zgłasza BUSY, a Pat nie zaczyna wywołania.

**Budowanie**
- Bash 3.2 z `set -u` zgłasza błąd na pustej tablicy.
- Opcje statyczne Fortranu tylko w `FFLAGS`/`FCFLAGS`.
- Asercja `PIPE_BUF` w `ardopcf` jest wyłączana przez `sed` w skrypcie.

## 6. Co jest sprawdzone

| Zakres | Stan |
|---|---|
| FT-710, VARA HF 500 i 2300 Hz | działa na żywo z bramkami |
| IC-706MKIIG, VARA FM narrow | działa na żywo |
| P2P przez VARA FM | działa między dwiema stacjami |
| IC-9700 | działa u testera z opcją „łącz bez czekania na wolny kanał” |
| IC-705 | otwarty problem, punkt 7.1 |
| Mercury, ION-HF, Data2G, ARDOP | eksperymentalne |
| Czat | brak potwierdzonego testu na żywo |
| Radio-only, MPS, test echo (1.12.0) | bez próby w eterze i na serwerze Winlink; „-T” sprawdzone na atrapie VARA i na `ardopcf` |
| Filtr według pasma modemu (1.12.0) | sprawdzony z `rigctld` i emulowanym FT-710, bez próby na radiu |

Wersje od 1.12.0 do 1.12.2 zostały przygotowane bez dostępu do macOS. Pierwszy krok po przejęciu: `swift test` i `./build-app.sh` na Macu.

## 7. Otwarte sprawy, w proponowanej kolejności

### 7.1 IC-705: połączenie zrywane przy pierwszym nadawaniu

Objaw w logu: `audio loop stalled`, `capture (no audio): timed out` albo `device is gone`, a we wcześniejszych wersjach błędy PTT `os error 35` i `RPRT -9`.

W czterech logach z wersji od 1.11.3 do 1.11.8 wynik zależy od pasma:

| Pasmo | Sesje, w których doszło do nadawania | Zerwane przy pierwszym nadawaniu |
|---|---|---|
| 80 m | 6 | 1 |
| 40, 30, 20 i 17 m | 18 | 18 |

Dźwięk i CAT idą tym samym kablem USB i zawodzą w tym samym momencie. Najbardziej prawdopodobną przyczyną jest więc **w.cz. wchodząca na kabel USB**, a nie błąd programu. To hipoteza, jeszcze niesprawdzona.

Najpierw test bez zmian w kodzie:
1. Ta sama częstotliwość 20 m na sztuczne obciążenie albo z minimalną mocą.
2. Jeśli wtedy działa: ferryty na kablu USB przy radiu i przy Macu, krótki kabel bez huba, dławik na linii antenowej.
3. Tryb radia DATA-U (PKTUSB), nie USB.

Dopiero gdy test na obciążeniu też zawiedzie, warto zmieniać kod. Pomysł: opcjonalny jeden strumień dupleksowy zamiast dwukrotnego otwierania karty, w `xara-patches/`. Nie został rozpoczęty ani zatwierdzony.

Komunikat z 1.11.9 radzi zwiększyć bufor nadawania i sprawdzić USB. Jeśli hipoteza się potwierdzi, trzeba dopisać w.cz. do komunikatu i do wiki.

### 7.2 Repozytorium bez `.github` i `.gitignore`

Na GitHubie brakuje obu (stan z 23 grudnia 2026), prawdopodobnie dlatego, że Finder ukrywa nazwy zaczynające się od kropki. Skutki: nie działają testy i budowanie wydań w Actions, a `winlink-key.txt` nie jest chroniony przed przypadkowym dodaniem. Trzeba je dodać przez `git add .gitignore .github`.

Dopóki `release.yml` nie działa, archiwa źródeł Hamlib, Mercury i Data2G trzeba dołączać do wydań ręcznie, bo tak obiecuje `THIRD-PARTY-NOTICES.md`.

### 7.3 Własny klucz programu Winlink

Zamawianie listy bramek przez radio wymaga klucza wydanego dla Maclinka przez Winlink Development Team. Lista przez internet działa bez klucza.

### 7.4 Dokumentacja

- `README.md` i `README.pl.md` opisują łatkę XaraNext nieaktualnie: AUHAL działa też po zapamiętaniu karty i po wymuszeniu w Ustawieniach, a łatka dodatkowo ponawia PTT po chwilowym błędzie CAT.
- `THIRD-PARTY-NOTICES.md` mówi, że składniki są bez zmian, choć XaraNext jest łatany (tabela już o tym mówi), a `ardopcf` dostaje własną warstwę dźwięku.
- Część znaczników git nie zgadza się z `VERSION` w tym samym commicie (v1.10.1, v1.10.3, v1.10.13). `release.yml` odrzuci taki znacznik.

### 7.5 Dalszy rozwój, bez ustalonego terminu

Formularze HTML (np. ICS-213), katalog Winlink, packet AX.25, wersja dla procesorów Intel, podpis Developer ID z notaryzacją, wcześniejsze ostrzeżenie o cichym wejściu audio.

## 8. Wydawanie wersji

1. `VERSION` w `build-app.sh` i sekcja w `CHANGELOG.md`.
2. `swift test`, potem próba na radiu.
3. `winlink-key.txt` obok skryptu i `./build-dmg.sh`.
4. Commit i znacznik `v<wersja>` zgodny z `VERSION`.
5. Gdy Actions działa: ze szkicu wydania usuń `.dmg` bez klucza, dodaj własny, zostaw archiwa źródeł i opublikuj. Dopiero publikacja pokazuje aktualizację użytkownikom.

## 9. Granice prawne

XaraNext jest niezależnym modemem zgodnym z VARA, na licencji MIT (Copyright (c) 2026 x0rro), którą trzeba zachować. Autor VARA może zmienić system w sposób, który zerwie zgodność. Nie wolno dołączać plików z VARA. Maclink nie jest związany z Winlink Development Team ani z EA5HVK.
