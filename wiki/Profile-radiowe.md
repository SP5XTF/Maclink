# Profile radiowe

Profil zawiera wszystko dla jednego radia. Zmieniasz go menu na pasku
narzędzi; za nim idą strojenie, modem, lista bramek i stacja domyślna.

| Ustawienie | Wartości |
|---|---|
| Rodzaj łączności | VARA HF, VARA FM |
| Tryb radia | HF: DATA-U (PKTUSB) albo USB · FM: FM albo DATA-FM (PKTFM) |
| Filtr odbiornika | HF: według pasma modemu (500 Hz: zwykły filtr radia, szersze: 3000 Hz) albo nie zmieniaj filtra |
| Modem | XaraNext (VARA), ARDOP, Mercury, ION-HF, Data2G — zobacz [Modemy](Modemy) |
| Pasmo | VARA HF: 500 / 2300 / 2750 Hz · VARA FM: narrow / wide · ARDOP: 200–2000 Hz |
| Sterowanie CAT | zewnętrzny serwer CAT albo wbudowany [Hamlib](Hamlib-PL) |
| PTT | przez serwer CAT albo VOX |
| Dźwięk | wejście i wyjście audio |
| Poziomy | suwak wysterowania (dB, ze wskaźnikiem TX i ALC), PTT lead/tail (ms), bufor nadawania (ms) |
| Zajęty kanał | czekaj na wolny kanał (domyślnie) albo *łącz bez czekania* |

**Tryb radia.** Jeśli radio ma tryb danych, wybierz DATA-U: radio bierze
wtedy dźwięk z wejścia danych i odcina mikrofon. Radia bez trybu danych (np.
IC-706MKIIG na KF) pracują w zwykłym **USB**: odłącz lub wycisz mikrofon,
wyłącz kompresor, ustaw szeroki filtr nadawania.

**Strojenie.** Maclink ustawia najpierw częstotliwość, potem tryb (wiele
radiów przy zmianie pasma przywraca tryb zapamiętany dla pasma) i odczytuje
radio. Jeśli tryb nadal się nie zgadza, nie nadaje i zgłasza to w logu.

## Kanał FM

W profilu FM Maclink po strojeniu ustawia też resztę kanału.
Bramki VARA FM pracują zwykle simpleksowo, więc domyślnie wysyła `R None`
(bez przesunięcia), `U TONE 0` i `U TSQL 0` (bez subtonu). Dzięki temu nie
przeszkadza DUP− czy subton zostawiony przez inny program. Dla bramki przez
przemiennik wybierz w menu stacji (lista RMS albo Ulubione) **Przemiennik
i subton…**: kierunek, przesunięcie w kHz, ton CTCSS i opcjonalnie TSQL.
Polecenia, których radio lub serwer CAT nie przyjmie, trafiają do logu jako
ostrzeżenie; gdy odrzucone jest `R None`, Maclink próbuje `R 0`, `R =`, `R OFF`,
a na końcu `O 0`. Całość wyłącza przełącznik „Ustawiaj przesunięcie i subton”
w profilu.

## Przykłady (sprawdzone)

**Yaesu FT-710** — zewnętrzny serwer CAT 127.0.0.1:4532 (CAT Share w FT-710
Control, włączone „Pozwól na PTT”), audio *USB Audio Device*, DATA-U, PTT
przez serwer CAT.

**Yaesu FT-710 z wbudowanym Hamlib** — model 1049, `/dev/cu.usbserial-…`,
38400 bodów, PTT CAT, audio *USB Audio Device*, DATA-U. W radiu wybierz
**preset dla emisji cyfrowych** (np. preset FT8), który wysyła dźwięk odbioru
na USB z tyłu i bierze modulację z USB — bez tego modem słyszy ciszę
(VU −120 dBFS).

**Icom IC-706MKIIG** — zewnętrzny program CAT na 127.0.0.1:4599 kluczujący
PTT linią RTS, karta dźwiękowa podłączona do radia, VARA FM narrow na 2 m
(albo USB na KF).

**Icom IC-9700** — wbudowany Hamlib, model 3081, `/dev/cu.usbserial-…20`,
115200 bodów, PTT przez CAT, DATA-FM, audio *USB Audio CODEC*. Jeśli modem
ciągle zgłasza zajęty kanał, włącz „Łącz bez czekania na wolny kanał” (i przed
połączeniem sprawdź wodospad).

Serwer CAT powinien nasłuchiwać tylko na 127.0.0.1: dostęp z sieci lokalnej
pozwala każdemu w sieci włączyć Twój nadajnik.

**Modem.** Poza XaraNext (VARA) profil KF może używać ARDOP, Mercury, ION-HF
albo Data2G — zobacz [Modemy](Modemy).
