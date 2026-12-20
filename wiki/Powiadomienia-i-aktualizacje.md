# Powiadomienia i aktualizacje

Ustawienia → **Powiadomienia**.

## Nowa poczta

Po sesji (ręcznej, cyklicznej albo P2P), która przyniosła nowe wiadomości,
macOS pokazuje powiadomienie, a ikona w Docku liczbę nieprzeczytanych. Za
pierwszym razem macOS pyta o zgodę; zmienisz ją w Ustawieniach systemowych →
Powiadomienia → Maclink. [Czat](Czat) powiadamia o połączeniu i nowych
wiadomościach, gdy Maclink jest w tle.

## Nowe wersje

Gdy **Sprawdzaj, czy jest nowa wersja Maclinka** jest włączone (domyślnie),
Maclink raz na dobę pyta GitHub o najnowsze opublikowane wydanie. Jeśli jest
nowsze od działającej kopii:

- u góry okna pojawia się pasek: **Co nowego** (opis zmian), **Pobierz**
  (otwiera plik `.dmg`), **Pomiń tę wersję**, × (przypomnij później);
- macOS pokazuje powiadomienie (raz na wersję); kliknięcie otwiera stronę
  wydania.

Ręcznie: **menu Maclink → Sprawdź uaktualnienia…** albo **Sprawdź teraz**
w Ustawieniach.

Prywatność: sprawdzenie to jedno anonimowe zapytanie HTTPS do
`api.github.com/repos/SP5XTF/Maclink/releases/latest`; wysyłany jest
tylko numer wersji aplikacji (w nagłówku User-Agent). Szkice i wersje testowe
są pomijane.

Wydania są sprawdzane w [SP5XTF/Maclink](https://github.com/SP5XTF/Maclink/releases)
(kopia zbudowana z forka używa własnego repozytorium; zobacz [Budowanie](Budowanie#wydania)).

## Instalacja aktualizacji

1. Pobierz nowy `Maclink-<wersja>.dmg`.
2. Zamknij Maclink, otwórz `.dmg` i przeciągnij Maclink do **Aplikacji**,
   zastępując starą wersję.
3. Jeśli Gatekeeper blokuje (wersje bez notaryzacji): Ustawienia systemowe →
   Prywatność i ochrona → **Otwórz mimo to**.

Ustawienia, profile radiowe, hasło (pęk kluczy), poczta, kontakty i historia
zostają.
