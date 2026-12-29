# Changelog / Historia zmian

## 1.12.3 — 2026-12-29

- **Report for the author** (Log tab or the Help menu): describe the problem,
  save one text file and send it by Mail, Messages or AirDrop. It contains the
  program and macOS versions, the Mac model, the active radio profile, audio
  devices and ports, and the log. API keys, e-mail addresses outside
  winlink.org and the Mac account name are removed. Maclink sends nothing by
  itself.
- The log is also kept on disk (`~/Library/Logs/Maclink`), so the report
  includes the previous run, e.g. after a crash. *Clear* deletes both copies.
- Clean-up: unused code and translations removed, comments and documentation
  corrected. No change to sound, CAT or PTT.
  / Raport dla autora (zakładka Log albo menu Pomoc): opis problemu, dane
  programu i Maca, profil radiowy i log w jednym pliku, gotowym do wysłania
  pocztą, przez Wiadomości albo AirDrop. Klucze API, adresy e-mail spoza
  winlink.org i nazwa konta na Macu są usuwane. Log jest też na dysku, więc
  raport obejmuje poprzednie uruchomienie. Usunięto nieużywany kod
  i poprawiono dokumentację; dźwięk, CAT i PTT bez zmian.

## 1.12.2 — 2026-12-27

- **Larger indicators** at the bottom of the window: PTT, busy and connected
  lamps are bigger and light up with a coloured background; the status text is
  larger too.
- The log warning about a radio filter narrower than the modem bandwidth and the
  help now explain its other effect: the modem sees the channel as busy all the
  time, so the call never starts. The filter itself was fixed in 1.12.0.
  / Większe wskaźniki PTT, zajętości i połączenia na dole okna. Ostrzeżenie
  o za wąskim filtrze i pomoc wyjaśniają, że modem widzi wtedy stale zajęty
  kanał i nie zaczyna wywołania (sam filtr poprawiono w 1.12.0).

## 1.12.1 — 2026-12-27

- **Menu language:** on a Mac set to a language other than English or Polish the
  window was in English, but the standard macOS menus (File, Edit, Window…) were
  in Polish. They are now in English too, and so are the microphone and location
  permission prompts. The language chosen in Settings also applies to these
  menus after restarting Maclink. / Standardowe menu macOS i pytania o zgodę są
  po angielsku, gdy system jest w innym języku niż polski; język wybrany
  w Ustawieniach obejmuje też te menu po ponownym uruchomieniu programu.

## 1.12.0 — 2026-12-26

- **Radio-only (Hybrid) fix:** VARA and ARDOP now call with the `-T` callsign
  that tells a Hybrid gateway the session is radio-only. Pat 1.0.1 ignored it
  for these modems, so radio-only sessions ran as ordinary Winlink ones.
- **Message pickup stations (MPS):** a new window (*MPS and echo…* above the
  gateway list, or Settings → Winlink account) lists the Hybrid gateways and
  saves up to 3 as your pickup stations. Needs the internet.
- **Echo test:** prepares a `/ping/` message to a Hybrid gateway and shows when
  the “Echo from…” reply is back. It is held back from ordinary Winlink and
  internet sessions.
- **Receive filter on HF** follows the modem bandwidth: the radio's normal
  filter for 500 Hz, 3000 Hz for wider modems (an FT-710 in DATA-U got 600 Hz
  every time). A profile can also leave the filter alone. The log shows the
  width and warns when it is narrower than the modem bandwidth.

  / Poprawka radio-only (Hybrid): VARA i ARDOP wołają znakiem z `-T`, wcześniej
  Pat go pomijał i sesje szły jak zwykłe. Wybór stacji odbioru (MPS). Test echo
  (`/ping/`) w sieci Hybrid. Filtr odbiornika na KF według pasma modemu albo bez
  zmian; log podaje szerokość i ostrzega przed za wąskim filtrem.

## 1.11.9 — 2026-12-21

- Clearer message when the modem audio loop stutters while transmitting through
  AUHAL: the previous text wrongly said “no audio”, but the capture is actually
  delivering samples — the device just drops out intermittently. The hint now
  points to raising the TX buffer and USB stability. / Poprawiony komunikat przy
  zacięciu pętli audio (AUHAL): audio działa, karta gubi się chwilowo.

## 1.11.8 — 2026-12-21

- The RMS stations **Map** toggle is now remembered between launches, so turning
  it off keeps it off.
- Handle the case where xara opens the sound card but receives no capture
  samples (“audio loop stalled” / “capture (no audio): timed out”, seen with an
  IC-705 USB CODEC): Maclink switches that device to the AUHAL audio path on the
  next attempt and logs a hint. New Settings option **Force AUHAL for modem
  audio** to use that path straight away. / Zapamiętany przełącznik mapy;
  obsługa zatrzymania pętli audio (przełączenie na AUHAL) i opcja wymuszenia AUHAL.

## 1.11.7 — 2026-12-21

- The log's first line now includes the Maclink version (“Maclink 1.11.7
  started”), so a log says which build produced it.
- CAT error messages no longer mention FT-710 Control / CAT Share when they do
  not apply: a failed CAT connection now reads “no connection to the radio over
  CAT — check the radio is on, the port or server is correct, and no other
  program is using it”, which fits both built-in Hamlib and an external CAT
  server. / Numer wersji w nagłówku logu; ogólny komunikat CAT zamiast
  wzmianki o FT-710 Control.

## 1.11.6 — 2026-12-21

- XaraNext rigctld PTT now retries a transient CAT error (the socket timing out
  as “Resource temporarily unavailable / os error 35”, or a momentary “RPRT -9”
  rig rejection) a few times, reconnecting between tries, instead of aborting
  the whole call on the first hiccup. Helps on radios whose CAT link is slow or
  briefly stalls (e.g. Icom CI-V). / PTT przez rigctld ponawia chwilowy błąd
  CAT zamiast zrywać połączenie po pierwszej próbie.

## 1.11.5 — 2026-12-21

- Fix connections failing after a single attempt on some radios (seen on Icom
  IC-705): the ALC/SWR meter polling added in 1.10.6 shared the session's
  rigctld with the modem's PTT, and on half-duplex CI-V radios the concurrent
  CAT reads collided with the PTT command (rig rejects with RPRT -9, or the
  socket returns os error 35), which made the modem abort the call. ALC/SWR is
  now polled only during band preview, not during Winlink/P2P/chat sessions. /
  Poprawka: zrywane połączenia po jednej próbie (Icom) z powodu kolizji odczytu
  ALC/SWR z PTT na tym samym serwerze CAT.

## 1.11.4 — 2026-12-21

- RMS stations toolbar fits at the minimum window size: the “Stacje RMS (…)”
  title no longer wraps one letter per line, the wide Winlink/Radio-only switch
  moved to the second row, and the minimum window width grew a little. / Pasek
  Stacji RMS mieści się przy minimalnym rozmiarze okna.

## 1.11.3 — 2026-12-21

- Winlink program key for the gateway-list-over-the-air feature can be baked
  into the `.dmg` you build and upload, so users get it without typing a key.
  `build-app.sh` reads it from `winlink-key.txt` (next to the script,
  git-ignored) or the `WINLINK_KEY` env var and writes it into the app's
  generated `Info.plist` — never into a source file or the repository. The
  Settings field becomes an optional override. Builds without a key still ask
  the user. (A key in a distributed binary is extractable, like Pat's.) Added
  `.gitignore`. / Klucz programu Winlink wbudowywany do budowanego .dmg
  z lokalnego pliku, poza repozytorium.

## 1.11.1 — 2026-12-20

- Update checks use the repository `SP5XTF/Maclink` by default (also for local
  builds without a GitHub remote); links to Releases and the wiki repository
  point there. / Aktualizacje sprawdzane domyślnie w SP5XTF/Maclink.

## 1.11.0 — 2026-12-20

- **Update notifications.** Once a day Maclink checks GitHub Releases for a
  newer published version. A bar at the top of the window offers *What's new*,
  *Download* and *Skip this version*, and macOS shows a notification (once per
  version). Manual check: Maclink menu → *Check for Updates…* or Settings →
  Notifications → *Check now*; the automatic check can be turned off there.
  The repository is built in at build time (`GITHUB_REPO`, set automatically by
  the release workflow, locally taken from `git remote origin`).
- In-app help: new topics *P2P, chat and scheduled connections* and
  *Notifications and updates*; troubleshooting entry for a silent modem
  (VU −120 dBFS — radio audio not routed to USB, e.g. FT-710 without a
  digital-mode preset).
- README (English and Polish) and the wiki rewritten and completed in both
  languages: new pages Mail, Modems, RMS stations, P2P and radio-only, Chat,
  Scheduled connections, Notifications and updates; release procedure in
  Building.
- / Powiadomienia o nowej wersji (GitHub Releases), nowe tematy pomocy,
  uzupełnione README i wiki po polsku i angielsku.

## 1.10.10 — 2026-12-19

- XaraNext can also play through AUHAL (`XARA_COREAUDIO_PLAYBACK=hal`, devices
  at 48 kHz). On a Mac where AudioQueue failed, Maclink now runs XaraNext with
  both capture and playback through AUHAL — the same path ARDOP (miniaudio)
  uses. Log reports AUHAL playback callbacks on close. / XaraNext: nadawanie też
  przez AUHAL na Macach, gdzie AudioQueue nie działał.

## 1.10.9 — 2026-12-19

- XaraNext AUHAL capture: started in the original order again (after the
  playback queue is set up, right before playback starts) and reports more in
  the log: device rate and channel count, and on close how many callbacks,
  samples and render errors there were. / XaraNext: AUHAL uruchamiany w
  pierwotnej kolejności i więcej diagnostyki w logu.

## 1.10.8 — 2026-12-19

- XaraNext capture falls back to AUHAL (the HAL output unit, as used by most
  macOS audio programs and by ARDOP) when AudioQueue input will not start
  (“AudioQueueStart: CoreAudio error -66681” on some Macs even with microphone
  access granted). Device rates other than 48 kHz are resampled. Maclink
  remembers such inputs and starts XaraNext with AUHAL directly next time
  (`XARA_COREAUDIO_CAPTURE=hal`). The change is a patch in `xara-patches/`,
  applied by build-app.sh. / XaraNext: odbiór przez AUHAL, gdy AudioQueue nie
  startuje (błąd -66681).

## 1.10.7 — 2026-12-18

- Maclink asks macOS for microphone access itself before starting any modem.
  Before, the first request came from the modem process; macOS could then show
  no prompt and refuse after ~12 s (XaraNext: “AudioQueueStart: CoreAudio error
  -66681”). When access is denied, the log says what to do and System Settings
  opens at Privacy & Security → Microphone. / Maclink sam prosi o zgodę na mikrofon
  przed startem modemu; przy błędzie wejścia audio log podpowiada, co zrobić.
- Hint in the log when ARDOP reports a clipping input (radio USB audio too loud).

## 1.10.6 — 2026-12-16

- Drive level is now a slider on top of a transmit level meter, with the value
  in dB and an ALC meter read from the radio over CAT (`l ALC`) while
  transmitting — in Settings and in the band preview next to the test tone.
  Changes apply to a running modem immediately and are saved in the profile.
  / Wysterowanie jako suwak ze wskaźnikiem nadawania i ALC z radia.

## 1.10.5 — 2026-12-11

- New **Chat** tab: keyboard chat station-to-station over VARA (XaraNext).
  Turn chat on (optionally tuning to a dial frequency), call a station by
  callsign, or wait – listening stays on and anyone can call you. Plain UTF-8
  text lines ending in CR, so it also works with simple VARA text terminals.
  History per station is saved on disk; a macOS notification arrives when a
  station connects or writes while Maclink is in the background. Not compatible
  with VarAC (closed protocol) and not available for ARDOP yet.
  / Nowa zakładka **Czat**: rozmowa na klawiaturze przez VARA, z nasłuchem,
  historią rozmów i powiadomieniami.

## 1.10.4 — 2026-12-11

- Compose refuses a message without text: Pat stored it but never sent it
  (“Ignoring invalid outbound message …: Empty body”, also with attachments only).
  Such messages already in the Outbox get a warning icon; P2P-only messages get a
  “P2P” badge. / Wiadomość bez treści nie jest już zapisywana (Pat jej nie wysyłał).
- First P2P session confirmed on air (VARA FM, SP5XTF ↔ SP5BOM).

## 1.10.3 — 2026-12-11

- Sidebar: icons in a fixed-size frame, so wide symbols (New folder, P2P,
  Scheduled connections) are no longer cut off on the left.
  / Ikony paska bocznego nie są już obcinane z lewej strony.

## 1.10.2 — 2026-12-11

- Build: ardopcf failed to compile on macOS (zf_log static check
  `ZF_LOG_BUF_SZ <= PIPE_BUF`: 4000 > 512 on macOS). The check only concerns atomic
  writes to pipes, which ardopcf does not use; build-app.sh now disables it.
  / Poprawka budowania ARDOP na macOS.

## 1.10.1 — 2026-12-11

- Author and thanks: “About Maclink” window (app menu) with the author, Tomasz
  SP5XTF, and thanks to Tomasz SP5BOM for support, testing and ideas; also in Help,
  README, the wiki footer and the app's copyright (Info.plist).
  / Autor (Tomasz SP5XTF) i podziękowania (Tomasz SP5BOM) w oknie „O programie”,
  pomocy, README i wiki.

## 1.10.0 — 2026-12-10

- Scheduled connections: new sidebar tab “Scheduled connections”, every 15 min …
  24 h, at fixed times counted from midnight (every 30 min: :00 and :30). Check
  favourite stations there; at each time Maclink tries them in
  order until one connects. Optional “only when there is mail to send”. Skips a
  time if a session is already running, keeps the Mac from idle sleep while on,
  shows the next time in the status bar and logs everything as [AUTO].
  Shows the next time and the result of the last one.
  / Połączenia cykliczne z ulubionymi stacjami (osobna zakładka „Połączenia cykliczne”).
- Radio-only (Winlink Hybrid network): switch “Winlink (CMS) / Radio-only (Hybrid)”
  above the RMS list (remembered, also used by scheduled connections) and
  “Connect radio-only” in the station menu. Pat connects with `radio_only=true`
  (callsign gets “-T”); a callsign with SSID is refused with a clear message.
  / Tryb radio-only (sieć Hybrid).
- Peer-to-peer: new sidebar tab “P2P”. Connect directly to another station
  (callsign + dial frequency, current profile) and listen for incoming P2P
  connections (`pat --listen … interactive`, radio tuned to an optional
  frequency, modem running). Incoming sessions are logged, shown in the status
  bar and added to the history; a manual gateway connection pauses listening and
  resumes it afterwards, scheduled connections skip while listening. Compose has
  “P2P only” (`pat compose --p2p-only`, kept when editing from the Outbox).
  / Połączenia P2P: wychodzące, nasłuch przychodzących, wiadomości „tylko P2P”.
- ARDOP modem (HF): ardopcf 1.0.4.1.3 ported to macOS by Maclink (`ardop-macos/`:
  ALSASound.c rewritten for miniaudio/CoreAudio, rest of ardopcf unchanged) and
  bundled. Profile modem “ARDOP (ardopcf)”, bandwidth 200/500/1000/2000, ARDOP
  gateway list (`pat rmslist -m ardop`), PTT keyed by Pat through the CAT server
  (`hamlib_rigs.maclink`, `ptt_ctrl`) or VOX, drive level from the profile
  (DRIVELEVEL), ardopcf web GUI with waterfall in the Modem tab. Works for P2P too.
  / Modem ARDOP (ardopcf przeniesiony na macOS).
- New-mail notifications (macOS banner with sender and subject) and unread count
  on the Dock icon, after every session including scheduled and P2P; switch in
  Settings → Notifications. / Powiadomienia o nowej poczcie i licznik w Docku.
- Map: centred on your QTH (locator from Settings) and zoomed to the nearest dozen
  gateways, instead of fitting all pins worldwide, which put the centre over the
  North Pacific. / Mapa wyśrodkowana na QTH.

## 1.9.2 — 2026-12-09

- FM profiles set the whole channel, not only frequency and mode: after `F` and `M`
  Maclink sends `R None`, `U TONE 0`, `U TSQL 0` (simplex), or for a station set up
  as a repeater `R -`/`R +`, `O <offset>`, `C <tone>`, `U TONE 1` and optionally TSQL.
  Station menu “Repeater and tone…” (RMS list and Favorites); commands the rig rejects
  are logged and do not stop the connection; can be turned off in the profile.
  / Profile FM ustawiają cały kanał: simpleks albo przesunięcie i subton przemiennika.
- If the CAT server rejects `R None` (e.g. RPRT -1), Maclink tries `R 0`, `R =`, `R OFF`
  and finally `O 0`, so DUP−/DUP+ left by another program is switched off (or the offset
  is zero). The FM channel is set right after tuning, before the frequency/mode check.
  / Gdy `R None` zostanie odrzucone, Maclink próbuje innych zapisów, a na końcu `O 0`.
- Gateway list over the air needs your own Winlink API key (Settings → Winlink
  account); Maclink no longer falls back to Pat's key, which the service rejects.
  / Lista bramek przez radio wymaga własnego klucza API Winlink.
- Release: THIRD-PARTY-NOTICES.md, license texts of Qt (LGPL-3) and the GNU Fortran
  runtime in the bundle, release workflow attaches Mercury and Data2G sources and
  takes its notes from this file. / Przygotowanie do wydania na GitHubie.

## 1.9.1 — 2026-12-02

- Data2G: sound through miniaudio (CoreAudio), as in the official Data2G macOS
  releases, instead of Qt Multimedia, which sent TX audio to the wrong output
  (headphones) while the rig was keyed. / Data2G: dźwięk przez miniaudio zamiast
  Qt Multimedia, które przy nadawaniu kierowało audio do słuchawek zamiast do radia.
- Data2G: the sound card is passed by its CoreAudio number when its name is not
  unique (two “USB Audio CODEC”) or is part of another device's name. / Karta
  podawana numerem, gdy nazwa nie jest jednoznaczna.
- build-app.sh also makes build/Maclink-<version>.dmg (skip with NO_DMG=1).
  / build-app.sh od razu tworzy też obraz .dmg.

## 1.9.0 — 2026-12-01

- Mercury modem (Rhizomatica v1.9.24) for HF profiles, with Mercury gateway list
  (service code MERCURY) and status from the VARA-style host channel.
  / Modem Mercury dla profili HF.
- ION-HF modem (v0.1.0-alpha.6) for HF profiles: settings written by Maclink,
  IONHF gateway list. / Modem ION-HF dla profili HF.
- Data2G modem (v0.5.1, headless data2g-host) for HF profiles, DATA2G gateway
  list. / Modem Data2G dla profili HF.
- Multiple message selection (Shift/Cmd) with bulk delete/move/archive and the
  Delete key; sorting remembered per folder and in RMS stations; double-click a
  gateway (also in Favourites, and in History to reconnect) to connect; SWR on
  the Modem tab while transmitting.
  / Zaznaczanie wielu wiadomości, zapamiętane sortowanie, podwójne kliknięcie
  bramki, SWR w zakładce Modem.
- RMS stations header shows the profile's modem (VARA HF, VARA FM, Mercury,
  ION-HF, Data2G). / Nagłówek Stacji RMS pokazuje modem profilu.

## 1.8.0 — 2026-11-30

First full release. / Pierwsze pełne wydanie.

- Mail: inbox, outbox, sent, archive, compose, reply, attachments.
  / Poczta: skrzynki, pisanie, odpowiedzi, załączniki.
- Winlink account in the keychain, account creation, password update.
  / Konto Winlink w pęku kluczy, zakładanie konta, zmiana hasła.
- Radio profiles for VARA HF and VARA FM, mode choice (DATA-U/USB, FM/DATA-FM).
  / Profile radiowe dla VARA HF i VARA FM, wybór trybu radia.
- CAT through an external server or built-in Hamlib 4.7.2 `rigctld`.
  / CAT przez zewnętrzny serwer albo wbudowany Hamlib 4.7.2.
- Modem window: waterfall (TX rows dimmed, passband-based contrast, FM view
  cropped), level meters, S/N, AFC, band preview.
  / Okno modemu: wodospad, mierniki, S/N, AFC, podgląd pasma.
- Modem window in the classic modem style: green waterfall, throughput chart,
  VU/AFC/S/N gauges, frame lamps. / Okno modemu w klasycznym stylu: zielony
  wodospad, wykres prędkości, wskaźniki VU/AFC/S/N, lampki ramek.
- Hamlib model list falls back to a built-in list (Hamlib 4.7.2) when
  `rigctld -l` is unavailable; a model number can be typed in. / Lista modeli
  Hamlib ma listę wbudowaną na wypadek braku `rigctld -l`; numer można wpisać.
- If rigctld stops during a session, the session ends with a clear message;
  CAT settings are locked while connected; a hint appears when the channel
  stays busy. / Gdy rigctld przestanie działać w trakcie sesji, sesja kończy
  się z komunikatem; ustawienia CAT zablokowane w czasie połączenia;
  podpowiedź przy długo zajętym kanale.
- Per-profile option to connect without waiting for a clear channel (Pat
  `--ignore-busy`). / Opcja profilu: łączenie bez czekania na wolny kanał.
- Audio and serial device lists load at startup (no false “not connected”
  after relaunch); the modem version shows in Settings. / Listy urządzeń
  wczytywane przy starcie (bez fałszywego „niepodłączone”).
- Test tone and live drive adjustment in band preview (TX audio path check).
  / Ton próbny i wysterowanie na żywo w podglądzie pasma.
- Contacts (addresses you send to are saved automatically; suggestions in To/Cc),
  favourite stations, connection history with “Connect again”.
  / Kontakty z podpowiedziami, ulubione stacje, historia połączeń.
- The compose window closes after “Outbox” (no duplicate messages).
  / Okno pisania zamyka się po „Do wysłania” (bez duplikatów).
- “Dziennik” renamed to “Log”, with Save to file. / „Dziennik” to teraz „Log”
  z zapisem do pliku.
- Mail search and sorting; your own folders with Move to. / Wyszukiwanie
  i sortowanie poczty; własne foldery i „Przenieś do”.
- Position report (typed, from the locator or Mac location). / Raport pozycji.
- Gateway list loads automatically from Pat's stored copy. / Lista bramek
  wczytuje się sama z pamięci Pat.
- Larger toolbar buttons with captions: “Radio” with the default station and
  “Telnet (internet)” with a network plug icon. / Większe przyciski z podpisami.
- Messages waiting in the Outbox can be edited. / Edycja wiadomości w „Do wysłania”.
- Fixed: the compose window stayed open although Pat had saved the message
  (non-zero exit code after “Message posted”). / Poprawka: okno pisania nie
  zamykało się mimo zapisania wiadomości.
- Gateway list by radio: request (INQUIRY / CMSWEBSVC, needs a Winlink API key)
  and automatic import of the SERVICE reply. / Lista bramek przez radio:
  zamówienie i automatyczny import odpowiedzi.
- Sorting by column header in Contacts (A–Z, Z–A, date, usage), RMS stations
  (distance by default) and history; “Radio:” label in the toolbar.
  / Sortowanie po nagłówkach kolumn; etykieta „Radio:” na pasku.
- Radio gateway lists for HF and FM are kept side by side (VARA FM codes 51/52
  confirmed). / Listy HF i FM z radia przechowywane razem.
- Star column in Connection history adds the station to Favourites.
  / Gwiazdka w historii połączeń dodaje stację do ulubionych.
- RMS stations like the Winlink gateway browser: search, mode filter, sort menu,
  band/bearing/path-quality columns, star, all bands, map with the path to the
  selected gateway. / Stacje RMS jak przeglądarka bramek Winlink, z mapą.
- Built-in VOACAP (voacapl 0.7.5) for path-quality predictions on HF gateways,
  no user setup. / Wbudowany VOACAP: prognoza jakości ścieżki do bramek KF.
- Live link status: speed, bytes, message progress; Connect/Disconnect.
  / Stan łącza na bieżąco, przycisk Połącz/Rozłącz.
- Tuning sets frequency before mode and verifies the mode; no transmitting in
  the wrong mode. / Strojenie: najpierw częstotliwość, potem tryb, z kontrolą.
- Current VARA keying kept after 1 January 2027 (VARA 4.9.3/4.4.3).
  / Obecne kluczowanie VARA także po 1 stycznia 2027.
- Cleanup of helper programs left over by a previous run.
  / Sprzątanie programów pomocniczych po poprzednim uruchomieniu.
- Busy modem ports are detected by connecting, not by binding (no false alarm
  right after a session ends). / Zajęte porty modemu wykrywane przez próbę
  połączenia (bez fałszywego alarmu zaraz po zakończeniu sesji).
- Pat no longer hangs after a session that started on a busy channel: it gets
  an open input instead of /dev/null, and Disconnect answers its busy-channel
  question. / Pat nie zawiesza się po sesji rozpoczętej na zajętym kanale.
- Audio devices with the same name are told apart by manufacturer and stored
  by identifier. / Urządzenia audio o tej samej nazwie rozróżniane producentem
  i zapamiętywane po identyfikatorze.
- Closing the window quits the app and stops the modem, Pat and rigctld.
  / Zamknięcie okna kończy aplikację i zatrzymuje modem, Pat i rigctld.
- Built-in help and user interface in English and Polish.
  / Wbudowana pomoc i interfejs po angielsku i po polsku.
