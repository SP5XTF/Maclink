# Maclink

**Poczta Winlink dla macOS przez radio KF i UKF.**
*[English version: README.md](README.md)*

Maclink to natywna aplikacja dla macOS (SwiftUI, Apple silicon, macOS 13+) do
poczty radiowej Winlink. Zawiera wszystko, czego potrzebuje —
[Pat](https://github.com/la5nta/pat) do obsługi poczty Winlink, modem
XaraNext zgodny z VARA (oraz modemy Mercury, ION-HF i Data2G),
[Hamlib](https://github.com/Hamlib/Hamlib) `rigctld` do sterowania radiem
i VOACAP do prognozy propagacji — więc użytkownik instaluje jeden plik `.dmg` i podaje
tylko dane konta Winlink.

> Zrzuty ekranu: zobacz [wiki](../../wiki).

## Możliwości

- skrzynki Odebrane, Do wysłania, Wysłane i Archiwum; pisanie, odpowiadanie,
  załączniki
- kontakty z podpowiedziami adresów, ulubione stacje, historia połączeń
- wyszukiwanie i sortowanie poczty, własne foldery, raporty pozycji
- konto Winlink: logowanie, zakładanie nowego konta, zmiana zapisanego hasła,
  e-mail do odzyskiwania hasła (hasło w pęku kluczy macOS)
- profile radiowe: kilka radiotelefonów, każdy z własnym sterowaniem CAT,
  kartą dźwiękową, sposobem PTT i rodzajem łączności (VARA HF albo VARA FM)
- modemy: XaraNext (zgodny z VARA), ARDOP (ardopcf przeniesiony na macOS), Mercury, ION-HF
  i Data2G (bramki tego samego modemu; Mercury, ION-HF, Data2G i ARDOP są eksperymentalne)
- sterowanie radiem przez zewnętrzny serwer CAT (np. CAT Share w FT-710
  Control) albo wbudowany Hamlib `rigctld` (ponad 300 modeli, port szeregowy)
- lista bramek RMS z częstotliwościami, odległością, azymutem i jakością ścieżki
  z VOACAP, mapa, sortowanie i wyszukiwanie, stacja domyślna dla każdego profilu
- lista bramek przez radio (zapytanie Winlink INQUIRY; wydania mają wbudowany klucz programu, można też wpisać własny)
- pełne ustawienie kanału FM po strojeniu: domyślnie simpleks, a dla wybranych
  stacji przesunięcie przemiennika i subton CTCSS
- połączenie jednym przyciskiem: strojenie, modem, wymiana poczty, rozłączenie
- połączenia cykliczne z ulubionymi stacjami (co 15 min … 24 h)
- połączenia radio-only (sieć Hybrid) i P2P (stacja–stacja), nasłuch P2P
- czat na klawiaturze stacja–stacja przez VARA (Maclink ↔ Maclink albo tekstowy terminal VARA)
- powiadomienia o nowej poczcie i licznik nieprzeczytanych w Docku
- powiadomienia o nowej wersji: raz na dobę Maclink sprawdza wydania na GitHubie
  i proponuje aktualizację (co nowego, pobierz, pomiń)
- okno modemu: wodospad z pasmem sygnału, mierniki odbioru i nadawania, S/N,
  AFC oraz podgląd pasma bez łączenia, ton próbny i suwak wysterowania ze
  wskaźnikiem nadawania i ALC odczytywanym z radia
- stan na bieżąco: prędkość łącza, bajty wysłane i odebrane, postęp wiadomości
- połączenie z Winlink CMS przez internet (telnet)
- wbudowana pomoc, interfejs po polsku i po angielsku
- log, gotowy do wysłania raport o problemie i opcjonalna diagnostyka sesji (raport, dziennik modemu, nagranie)

## Sprawdzone w eterze

| Radio | Sterowanie | Tryb | Wynik |
|---|---|---|---|
| Yaesu FT-710 | FT-710 Control (CAT Share) | VARA HF 500/2300 | ✅ |
| Icom IC-706MKIIG | zewnętrzny program CAT, PTT przez RTS | VARA FM narrow, 2 m | ✅ |
| Icom IC-9700 (tester) | wbudowany Hamlib, PTT przez CAT | VARA FM narrow, 2 m | ✅ z „łącz bez czekania” |
| Yaesu FT-710 (tester) | wbudowany Hamlib, PTT przez CAT | VARA HF | ✅ z presetem dla emisji cyfrowych (dźwięk przez USB) |
| Maclink ↔ Maclink | — | P2P przez VARA FM | ✅ |

Inne radia obsługiwane przez Hamlib powinny działać, ale nie były jeszcze
sprawdzane. Zgłoszenia mile widziane w [Issues](../../issues).

## Instalacja

1. Pobierz `Maclink-<wersja>.dmg` z [Releases](https://github.com/SP5XTF/Maclink/releases) i przeciągnij
   Maclink do folderu Aplikacje.
2. Przy pierwszym uruchomieniu podaj znak, lokator i hasło Winlink albo załóż
   nowe konto.
3. Ustaw profil radia (Ustawienia → Profil radia / Radio).
4. Wybierz stację RMS i kliknij **Połącz**.

Wersje bez notaryzacji Apple są po pobraniu blokowane przez Gatekeeper:
dopuść aplikację w Ustawieniach systemowych → Prywatność i ochrona →
„Otwórz mimo to”.

**Aktualizacja.** Maclink sam informuje o nowej wersji (można to wyłączyć
w Ustawieniach → Powiadomienia; ręcznie: menu Maclink → „Sprawdź
uaktualnienia…”). Pobierz nowy `.dmg` i przeciągnij Maclink do Aplikacji,
zastępując starą wersję. Ustawienia, hasło i poczta zostają.

Pełna dokumentacja: **[wiki](../../wiki)**.

## Budowanie

Wymagania: Xcode lub Command Line Tools, Rust (`cargo`), Go 1.26+ oraz z Homebrew
`brew install gcc qt cmake` (gfortran do VOACAP, Qt i CMake do Data2G).

```sh
./build-app.sh     # buduje build/Maclink.app i build/Maclink-<wersja>.dmg, otwiera aplikację
./build-dmg.sh     # to samo bez otwierania, z podpisem Developer ID i notaryzacją, jeśli ustawione
swift test         # testy jednostkowe
```

Skrypt pobiera i buduje przypięte wersje: Pat v1.0.1, XaraNext 1.0.0, Hamlib
4.7.2 (z kontrolą sumy), VOACAP (voacapl 0.7.5), Mercury v1.9.24, ION-HF
v0.1.0-alpha.6 i Data2G v0.5.1, ARDOP ardopcf 1.0.4.1.3 (z warstwą dźwięku macOS z `ardop-macos/`). Użytkownik `.dmg` nie potrzebuje żadnego z tych
narzędzi. XaraNext dostaje łatkę Maclinka z `xara-patches/` (ścieżka dźwięku AUHAL,
używana, gdy zwykła zawiedzie albo po wymuszeniu w Ustawieniach, i ponowienie PTT
po błędzie CAT), a Pat łatkę z `pat-patches/` (znak z `-T` w sesjach radio-only). Podpis Developer
ID i notaryzacja są opcjonalne, zobacz [Budowanie](../../wiki/Budowanie).

**Wydanie.** Ustaw `VERSION` w `build-app.sh`, dodaj w `CHANGELOG.md` sekcję
`## <wersja> — <data>` i wypchnij znacznik `v<wersja>`. GitHub Actions
(`.github/workflows/release.yml`) uruchamia testy, buduje `.dmg` z wpisaną nazwą
repozytorium (do sprawdzania aktualizacji) i tworzy **szkic** wydania z opisem
z CHANGELOG i archiwami źródeł. Dopiero opublikowanie szkicu sprawia, że
zainstalowane kopie zaproponują aktualizację. Lokalne budowanie bierze nazwę
repozytorium z `git remote origin` (domyślnie `SP5XTF/Maclink`) albo z `GITHUB_REPO=właściciel/nazwa ./build-app.sh`.

## Jak to działa

- Maclink ma własny plik konfiguracji Pat
  (`~/Library/Application Support/Maclink/pat-config.json`, uprawnienia 0600)
  i nie zmienia samodzielnej instalacji Pat. Skrzynka jest w domyślnym miejscu
  Pat, więc oba programy widzą te same wiadomości.
- Hasło nigdy nie trafia do tego pliku: Pat dostaje je z pęku kluczy
  w zmiennej środowiska `PAT_SECURELOGINPASSWORD`.
- Modem działa tylko w czasie sesji albo podglądu pasma. Pat łączy się z nim
  przez przekaźnik Maclink (porty 8310/8311 → 8300/8301), który liczy bajty.
  Wodospad i mierniki pochodzą z interfejsu WWW modemu (tylko podgląd).
- Z Hamlib Maclink uruchamia `rigctld` tylko na czas sesji i potem zwalnia
  port szeregowy.
- Sprawdzanie aktualizacji to jedno anonimowe zapytanie do API GitHub
  (`/repos/SP5XTF/Maclink/releases/latest`) raz na dobę; poza ruchem
  Winlink nic więcej nie opuszcza Maca.

## Ograniczenia

- Winlink przesyła tekst w ISO-8859-1: litery spoza tego zestawu (ą, ę, ł…)
  są przy wysyłce zamieniane na litery bez ogonków.
- VARA HF 4.9.3 i VARA FM 4.4.3 (20 listopada 2026) wycofały zmianę
  kluczowania planowaną na 1 stycznia 2027; Maclink zostaje przy obecnym
  kluczowaniu. Zgodność zależy od autora VARA i może się zmienić.
- Tylko Apple silicon.

## Autor

Autor aplikacji: **Tomasz SP5XTF**.

Podziękowania dla **Tomasza SP5BOM** za wsparcie, testy i pomysły w rozwoju aplikacji.

## Zastrzeżenia

Maclink jest niezależnym projektem, niezwiązanym z Winlink Development Team ani
z EA5HVK, autorem VARA, i przez nich nieautoryzowanym. Nazwy *Winlink* i *VARA*
należą do ich właścicieli i służą tu wyłącznie do opisu zgodności. XaraNext to
niezależny modem zgodny z VARA, rozwijany przez osoby trzecie. Korzystaj
z niego zgodnie ze swoim pozwoleniem i przepisami.

## Licencja

Maclink jest udostępniany na [licencji MIT](LICENSE). Dołączone komponenty
mają własne licencje (kopie w `Maclink.app/Contents/Resources`, wersje i źródła
w [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md)):

- Pat — MIT
- Mercury (Rhizomatica) — GPL-3
- ION-HF (N0JLF) — Apache-2.0
- Data2G (AA2IL) — Artistic License 2.0 z wyjątkiem dla aplikacji
- Qt 6 (Core, Network; używane przez Data2G) — LGPL-3
- XaraNext / xara — MIT, Copyright (c) 2026 x0rro
- ARDOP (ardopcf) — MIT; miniaudio — public domain / MIT-0
- Hamlib — LGPL (biblioteka) i GPL (`rigctld`)
- VOACAP (voacapl) — domena publiczna (praca rządu USA); biblioteki GNU Fortran —
  GPL-3 z wyjątkiem GCC Runtime Library Exception

Archiwa źródeł Hamlib, Mercury i Data2G są dołączane do każdego wydania.
