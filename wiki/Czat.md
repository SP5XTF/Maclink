# Czat

Zakładka **Czat** to rozmowa na klawiaturze z inną stacją przez VARA (profil
z modemem XaraNext).

1. Opcjonalnie wpisz częstotliwość VFO (dial) — Maclink nastroi radio. Puste
   pole zostawia bieżącą częstotliwość.
2. **Włącz czat.** Modem startuje i nasłuchuje; od teraz każdy może Cię zawołać.
3. Wpisz znak i kliknij **Wołaj** — albo czekaj na wywołanie.
4. Pisz i naciśnij **Enter** (albo ⌘↩), żeby wysłać. Twoje wiadomości są po
   prawej, drugiej stacji po lewej, informacje o połączeniu pośrodku.
5. **Rozłącz** kończy łączność; nasłuch wraca sam. **Wyłącz czat** zatrzymuje
   modem i zwalnia radio.

- Po drugiej stronie może być Maclink albo tekstowy terminal VARA: tekst czatu
  to UTF-8, jeden wiersz na wiadomość, zakończony CR.
- Rozmowy są zapisywane na dysku osobno dla każdej stacji; lista po lewej
  przełącza między nimi, menu pod prawym przyciskiem woła stację ponownie albo
  usuwa rozmowę.
- Gdy Maclink jest w tle, macOS pokazuje powiadomienie o połączeniu i nowych
  wiadomościach.
- Przed wołaniem sprawdzana jest zajętość kanału; z „Łącz bez czekania na wolny
  kanał” w profilu ten krok jest pomijany.
- Gdy czat jest włączony, sesje pocztowe, nasłuch P2P i połączenia cykliczne
  czekają — czat zajmuje radio i modem.

**Ograniczenia:** nie współpracuje z VarAC (zamknięty protokół). Nie działa
z ARDOP. Stacja, która woła Cię Patem (poczta Winlink/P2P), nie jest
rozmówcą czatu — do poczty służy zakładka P2P.
