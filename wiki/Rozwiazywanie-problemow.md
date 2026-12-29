# Rozwiązywanie problemów

**Brak połączenia z serwerem CAT** — program sterujący radiem musi działać
z włączonym serwerem CAT, a adres i port muszą zgadzać się z profilem.
W FT-710 Control włącz też „Pozwól na PTT”.

**Modem kończy pracę zaraz po starcie** — zwykle urządzenie audio (brak albo
złe) albo brak zgody na mikrofon (Ustawienia systemowe → Prywatność i ochrona
→ Mikrofon).

**„audio loop stalled” / „capture (no audio): timed out” w logu, jeden krótki
nadaw i cisza** — xara otworzyła kartę, ale nie dostaje z niej próbek, więc
pętla audio staje i watchdog zwalnia PTT. Maclink przy następnej próbie
przełącza tę kartę na ścieżkę AUHAL; możesz też od razu włączyć **Wymuś AUHAL
dla dźwięku modemu** w Ustawieniach. Jeśli dalej staje, sprawdź, czy wybrane
wejście to na pewno radio i czy nie zajmuje go inny program.

**Modem nic nie słyszy (VU −120 dBFS, pusty wodospad)** — modem dostaje ciszę:
radio nie wysyła dźwięku odbioru na USB. W trybie DATA radio musi kierować
dźwięk na gniazdo USB/tylne: FT-710 — wybierz preset dla emisji cyfrowych
(np. FT8) z dźwiękiem przez USB z tyłu; Icom — DATA MOD = USB i rozsądny
poziom USB AF OUTPUT. Potem sprawdź miernik odbioru w Podglądzie pasma.

**Radio się stroi i przełącza na DATA, a połączenie od razu się kończy
i wraca „Połącz”** — modem zakończył pracę zaraz po starcie. Zajrzyj do Logu:
zwykle to problem z dźwiękiem (zobacz wyżej i niżej).

**XaraNext: „AudioQueueStart: CoreAudio error -66681”** — CoreAudio nie
uruchomił wejścia audio. Najpierw sprawdź zgodę na mikrofon (Maclink zapisuje
w logu, co macOS o niej mówi). XaraNext w Maclinku przełącza się wtedy sam na
AUHAL i zapamiętuje to dla danej karty. `sudo killall coreaudiod` restartuje
usługę dźwięku macOS, jeśli się zawiesiła.

**Karta dźwiękowa znika i wraca w Konfiguratorze MIDI Audio** — rozłączenie na
poziomie USB: spróbuj innego kabla lub portu, unikaj hubów bez zasilania
i przejściówek USB-C, dodaj ferryty, jeśli dzieje się to przy nadawaniu.

**ARDOP: „Your input signal is probably clipping”** — dźwięk z radia jest za
głośny: zmniejsz poziom wyjścia USB/DATA w radiu (FT-710: menu poziomu wyjścia
danych), aż komunikat zniknie.

**Wiadomość zostaje w „Do wysłania”** — Pat pomija wiadomości z pustą treścią
(„Empty body” w logu); Maclink oznacza je pomarańczowym ostrzeżeniem. Edytuj
wiadomość i dopisz tekst. W P2P wysyłane są tylko wiadomości, których jedynym
adresatem jest druga stacja.

**„Address already in use” / porty modemu zajęte** — inny modem trzyma porty
8300/8301/8100 (ARDOP: 8515/8516). Maclink sam zamyka programy pozostawione przez poprzednie
uruchomienie, a każdy inny wskazuje w logu. Ręcznie:
`lsof -nP -iTCP:8300 -sTCP:LISTEN`, potem zamknij program (np. `pkill -x xara`).

**Dwa urządzenia audio o tej samej nazwie** — lista pokazuje producenta,
a Maclink zapamiętuje identyfikator urządzenia. Zawiera on gniazdo USB: po
przełożeniu kabla do innego gniazda wybierz urządzenie ponownie.

**Radio nie przełączyło trybu** — Maclink nie nadaje w złym trybie. Sprawdź
program CAT albo wypróbuj [Hamlib](Hamlib-PL).

**Hamlib: rigctld nie startuje** — port szeregowy zajmuje inny program albo
model, prędkość lub adres CI-V nie pasują do radia. Zobacz linie HAMLIB w logu.

**Kilka portów szeregowych jednego radia** — radia Icom z USB (IC-705,
IC-7300, IC-9700) tworzą dwa porty; CI-V jest zwykle na pierwszym
(`/dev/cu.usbserial-…20`). Ze sterownikiem Silicon Labs ten sam port widać też
jako `/dev/cu.SLAB_USBtoUART` — używaj jednej nazwy.

**Kanał ciągle zajęty** — jeśli wodospad pokazuje tylko szum, modem bierze
szum odbiornika za ruch: wycisz wyjście audio radia przy braku sygnału
(blokada szumów, *USB AF SQL* w Icomach) albo zmniejsz poziom audio. Tak samo działa filtr radia węższy niż pasmo modemu
(np. 600 Hz przy 2300 Hz): ustaw w profilu filtr *według pasma modemu*.

**Bramka nie odpowiada** — sprawdź propagację i pasmo, pełną moc bez ALC,
spróbuj innej bramki.

**Porty 8310/8311 zajęte** — Maclink przekazuje na nich ruch Pat ↔ modem;
zamknij program, który ich używa.

**Zgłaszanie problemu** — zakładka Log albo menu Pomoc → *Raport dla autora…*:
opisz problem, zapisz plik i wyślij go. Zawiera ustawienia aktywnego profilu
i log z tego i poprzedniego uruchomienia, bez hasła i klucza API; mogą w nim być
znaki stacji i tematy wiadomości. Przy kłopotach z dźwiękiem włącz też
Ustawienia → Diagnostyka, powtórz próbę i dołącz pliki z `~/Maclink-sesje`.
Zgłoszenia na GitHubie są publiczne: najpierw usuń prywatne dane.
