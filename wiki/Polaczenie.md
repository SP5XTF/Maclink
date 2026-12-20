# Połączenie

**Połącz** stroi radio, uruchamia modem, wywołuje bramkę i wymienia pocztę
(wysyła „Do wysłania”, odbiera nowe wiadomości). W trakcie połączenia przycisk
zmienia się w **Rozłącz**, które kończy połączenie poprawnie. Potem modem się
zatrzymuje, a karta dźwiękowa jest znów wolna.

## Pasek stanu
- bramka i czas połączenia
- prędkość modemu, np. `⇡ 88 bit/s · P4` (strzałka = nadawanie/odbiór, P = poziom modulacji)
- bajty wysłane ↑ / odebrane ↓
- bieżąca wiadomość i postęp
- lampki PTT, zajętości i połączenia, S/N, profil oraz częstotliwość i tryb radia

## Dobór pasma (orientacyjnie)
- w dzień, 300–600 km: 40 m · wieczorem i w nocy do ok. 800 km: 80 m
- ponad 1000 km: 30 m, 20 m i wyżej · UKF: VARA FM na 2 m / 70 cm

## Raport pozycji
**Raport pozycji** (pasek narzędzi) zapisuje w „Do wysłania” położenie — wpisane,
ze środka lokatora albo z usług lokalizacji macOS — i komentarz; wyjdzie przy
najbliższym połączeniu.

## Internet
**Telnet (internet)** wymienia pocztę z Winlink CMS przez telnet, bez radia — przydaje
się do sprawdzenia konta i poczty.

Jeśli modem zgłosi koniec połączenia, a Pat nie zakończy pracy, Maclink
zamyka sesję sam po ok. 12 sekundach.

## Inne sposoby łączenia

- [P2P i radio-only](P2P-i-radio-only) — stacja–stacja oraz sieć Hybrid bez internetu
- [Czat](Czat) — rozmowa na klawiaturze przez VARA
- [Połączenia cykliczne](Polaczenia-cykliczne) — automatyczne połączenia z ulubionymi stacjami
- [Stacje RMS](Stacje-RMS) — lista bramek, VOACAP, mapa, lista przez radio, ulubione i historia

## Przed nadawaniem

Maclink sprawdza kanał przed wywołaniem (detektor zajętości modemu). Opcja
profilu *Łącz bez czekania na wolny kanał* pomija ten krok — używaj jej tylko
wtedy, gdy dźwięk z radia sprawia, że detektor stale widzi zajęty kanał,
i najpierw spójrz na wodospad. Maclink nie nada, jeśli po strojeniu radio nie
jest w trybie z profilu.
