# P2P i radio-only

## Radio-only (Winlink Hybrid)

Nad listą bramek przełącz **Winlink (CMS)** na **Radio-only (Hybrid)**. Poczta
idzie wtedy przez sieć bramek Hybrid drogą radiową, bez internetu po stronie
bramki — przydatne, gdy internet nie działa.

- Działa tylko z bramkami należącymi do sieci Hybrid.
- Znak musi być bez SSID (Pat sam dopisuje `-T`).
- Pojedyncze połączenie radio-only: menu stacji → *Połącz radio-only
  (Hybrid)*; przełącznik zostawia ustawienie dla wszystkich połączeń.

## P2P (stacja–stacja)

Zakładka **P2P** wymienia pocztę bezpośrednio z inną stacją, bez bramki
i bez internetu. Druga stacja musi mieć włączony nasłuch P2P (Maclink, Pat albo
Winlink Express) na tej samej częstotliwości i w tym samym modemie.

**Połącz z inną stacją:** wpisz znak i częstotliwość VFO (dial); używany jest
bieżący profil radia i modem. Wysyłane są tylko wiadomości, których **jedynym**
adresatem jest ta stacja; poczta do innych czeka na zwykłe połączenie Winlink.
Zakładka pokazuje, ile takich wiadomości czeka.

**Nasłuch połączeń przychodzących:** Maclink stroi radio (jeśli podano
częstotliwość), uruchamia modem i czeka. Każda sesja przychodząca trafia do
logu i historii, poczta do Odebranych, pojawia się też powiadomienie.
Ręczne połączenie z bramką wstrzymuje nasłuch na swój czas, a potem go
wznawia; połączenia cykliczne są w czasie nasłuchu pomijane.

**Tylko P2P** w oknie pisania oznacza wiadomość tak, że nigdy nie pójdzie przez
serwer Winlink — tylko w sesji P2P z adresatem.

Wskazówki:
- obie stacje potrzebują tego samego modemu i pasma (np. VARA FM narrow);
- umówcie się na częstotliwość i sprawdźcie na wodospadzie, czy jest wolna;
- wiadomość musi mieć treść (Pat pomija puste).

Sprawdzone: Maclink ↔ Maclink przez VARA FM.
