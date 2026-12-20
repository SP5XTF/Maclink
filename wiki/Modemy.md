# Modemy

Modem wybiera się w [profilu radiowym](Profile-radiowe) (Ustawienia → Profil
radia → *Modem*). Wszystkie modemy są w aplikacji; każdy łączy się tylko
z bramkami pracującymi tym samym modemem, a lista [Stacje RMS](Stacje-RMS)
pokazuje takie bramki dla bieżącego profilu.

| Modem | Łącze | Bramki | Stan |
|---|---|---|---|
| **XaraNext (VARA)** | VARA HF 500 / 2300 / 2750 Hz, VARA FM narrow / wide | VARA HF i VARA FM | główny modem, sprawdzony w eterze |
| **ARDOP (ardopcf)** | ARDOP 200 / 500 / 1000 / 2000 Hz, KF | ARDOP | eksperymentalny |
| **Mercury** | KF | Mercury (kod usługi MERCURY) | eksperymentalny |
| **ION-HF** | KF | ION-HF (kod usługi IONHF) | eksperymentalny, alfa |
| **Data2G** | KF | Data2G (kod usługi DATA2G) | eksperymentalny |

## XaraNext (zgodny z VARA)

Niezależny modem zgodny z VARA HF i VARA FM (na bazie *xara*, licencja MIT).
To nie jest VARA i nie ma związku z EA5HVK. Ustawienia: pasmo (KF), narrow/wide
(FM), wysterowanie, PTT lead/tail, bufor nadawania. Wodospad, mierniki, ton
próbny i suwak wysterowania są w [oknie modemu](Okno-modemu). Z XaraNext
działają [Czat](Czat) i [P2P](P2P-i-radio-only).

Dźwięk: XaraNext używa CoreAudio *AudioQueue*. Jeśli na danym Macu AudioQueue
nie wystartuje (błąd −66681), wersja Maclinka sama przełącza go na *AUHAL*
i zapamiętuje to dla danej karty dźwiękowej.

## ARDOP (ardopcf)

Darmowy, otwarty modem KF. Maclink zawiera **ardopcf 1.0.4.1.3** z własną
warstwą dźwięku dla macOS (ardopcf sam nie obsługuje dźwięku na macOS).
Wybierz pasmo: 200, 500, 1000 albo 2000 Hz.

- **PTT:** przy *CAT* Pat kluczuje radio przez serwer CAT Maclinka (wbudowany
  Hamlib `rigctld` albo zewnętrzny serwer zgodny z rigctld, np. CAT2RIG);
  przy *VOX* radio robi to samo.
- **Wysterowanie** z profilu trafia do ardopcf jako `DRIVELEVEL`.
- Zakładka Modem pokazuje **interfejs WWW ardopcf** (wodospad i stan).
- Komunikat „Your input signal is probably clipping” oznacza za głośny dźwięk
  z radia — zmniejsz poziom wyjścia USB/DATA w radiu.
- Czat nie działa z ARDOP.

## Mercury, ION-HF, Data2G

Bramek tych modemów jest niewiele (przykłady: YO4CIL-3 Mercury, YO4CIL-6
ION-HF, YO4CIL-5 Data2G). Są dołączone do eksperymentów:

- **Mercury** (Rhizomatica, GPL-3). PTT przez serwer CAT wymaga pełnego
  protokołu rigctld (wbudowany Hamlib go zapewnia). Brak wodospadu w Maclinku.
- **ION-HF** (N0JLF, alfa). W czasie połączenia otwiera własne małe okno
  z wodospadem; radio, karty dźwiękowe i PTT przekazuje mu Maclink.
- **Data2G** (AA2IL). Działa bez własnego okna, karty dźwiękowe wybiera po
  nazwie (albo numerze, gdy nazwy się powtarzają), PTT przez serwer CAT albo VOX.

## Który wybrać

Na co dzień **XaraNext**: bramek VARA jest zdecydowanie najwięcej. ARDOP —
gdy w pobliżu są bramki ARDOP albo do eksperymentów z otwartym protokołem.
