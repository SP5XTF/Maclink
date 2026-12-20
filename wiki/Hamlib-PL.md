# Hamlib (wbudowany CAT)

Przy **Sterowanie → Hamlib (wbudowany)** Maclink sam steruje radiem przez port
szeregowy, używając dołączonego do aplikacji `rigctld` z Hamlib 4.7.2.

| Pole | Uwagi |
|---|---|
| Model radia | lista ponad 300 modeli z wyszukiwarką (`rigctld -l`) |
| Port szeregowy | `/dev/cu.*`, odśwież po podłączeniu radia |
| Prędkość | taka sama jak w menu CAT radia |
| Adres CI-V | tylko Icom, szesnastkowo (np. `58` dla IC-706MKIIG); puste = domyślny |
| PTT w Hamlib | CAT, RTS, DTR albo brak; opcjonalnie osobny port PTT |
| Parametry dodatkowe | przekazywane jako `-C`, np. `serial_handshake=None` |

`rigctld` działa tylko w czasie sesji albo ręcznego odczytu radia; poza tym
port szeregowy jest wolny. W tym czasie nie może go używać inny program.
Komunikaty `rigctld` są w logu z oznaczeniem **HAMLIB**.

Gotowe ustawienia: FT-710 = model 1049, 38400 bodów, PTT CAT; IC-706MKIIG =
model 3011, 9600 bodów, CI-V 58, PTT RTS. Profile domyślnie nadal używają
zewnętrznego serwera.

Bez wbudowanego `rigctld` Maclink użyje go z Homebrew (`brew install hamlib`).
