# Okno modemu

Zakładka **Modem** pokazuje, co słyszy modem.

- **Wodospad** pasma audio (HF 0–3 kHz; w FM przycięty do użytecznej części)
  z zaznaczonym pasmem sygnału VARA. Kontrast dopasowuje się do szumu w paśmie
  sygnału. Wiersze z czasu nadawania są szare, z czerwonym znacznikiem przy
  lewej krawędzi, i nie wpływają na kontrast odbioru.
- **Miernik odbioru** (dBFS): szum pasma w zielonym zakresie, silne sygnały
  poza czerwonym. *PRZESTER* oznacza obcięte próbki.
- **Miernik nadawania**: razem z wysterowaniem pozwala uzyskać pełną moc bez ALC.
- **Suwak wysterowania** (−40…0 dB): suwak na wskaźniku poziomu nadawania,
  z wartością w dB i wskaźnikiem **ALC** odczytywanym z radia przez CAT
  (`l ALC`) w czasie nadawania (szary, gdy radio albo serwer CAT nie podaje
  ALC). Zmiana działa od razu w pracującym modemie i zapisuje się w profilu;
  strzałki zmieniają o 1 dB. Ta sama kontrolka jest w Ustawieniach.
- **S/N**, **AFC** (korygowana odchyłka częstotliwości), **powtórzenia**,
  **bufor**, **wysterowanie**.

- **Wykres prędkości**: prędkość modemu w ostatnich trzech minutach.
- **Wskaźniki** VU, AFC i S/N oraz **lampki ramek** DATA, ACK, NACK, REQ, IDLE,
  BREAK, QRT (zielona = odebrana, pomarańczowa = nadana).
- **Kolory wodospadu**: zielony (klasyczny wygląd modemu, czerwone granice
  pasma) albo kolorowy.

**Ton próbny** (w podglądzie pasma): radio nadaje ton z modemu najwyżej 20 s —
sprawdź moc, ALC i czy dźwięk trafia do właściwego radia; wysterowanie zmienisz
suwakiem. Sama nośna oznacza, że dźwięk idzie do innej karty albo radio
bierze modulację z innego wejścia (Icom: DATA MOD = USB).

**Podgląd pasma** uruchamia sam modem, bez łączenia: widać, czy kanał jest
wolny, i można ustawić poziomy przed sesją.

Przy **ARDOP** zakładka pokazuje zamiast tego interfejs WWW ardopcf (jego
wodospad i stan); Mercury, ION-HF i Data2G nie mają wodospadu w Maclinku
(ION-HF otwiera własne okno). Zobacz [Modemy](Modemy).

Na pasku stanu widać też **SWR** odczytany z radia w czasie nadawania, jeśli
radio i serwer CAT go podają.

W FM obraz wygląda inaczej niż na KF: przy otwartej blokadzie szumów widać szum
odbiornika rosnący ku wyższym częstotliwościom; stacja VARA FM go wycisza
i widać ją jako równy prostokąt.
