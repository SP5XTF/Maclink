# Maclink: instrukcje dla Copilota

Maclink to natywny klient poczty Winlink dla macOS (SwiftUI, Swift Package, macOS 13+, Apple silicon). Steruje radiem i uruchamia jako osobne procesy programy Pat, XaraNext, rigctld i inne modemy. Autor nie jest zawodowym programistą: odpowiadaj po polsku, prosto, i podawaj dokładne kroki.

Przed większą zmianą przeczytaj `docs/PROJEKT.md` (architektura, decyzje, pułapki, otwarte sprawy). Historia wersji jest w `CHANGELOG.md`.

## Budowanie i testy

- Testy: `swift test` (tylko macOS, z Xcode). Uruchom po każdej zmianie w Swifcie.
- Aplikacja: `./build-app.sh`. Obraz dysku: `./build-dmg.sh`. Pierwsze budowanie pobiera i kompiluje programy pomocnicze.
- Na Linuksie i Windows projekt się nie zbuduje (SwiftUI, AppKit, CoreAudio). Nie pisz, że zmiana jest sprawdzona, jeśli `swift test` nie przeszedł na macOS.
- Zmian w dźwięku, CAT i PTT testy nie sprawdzą. Powiedz autorowi, co ma sprawdzić na radiu.

## Zasady stałe

- Klucz programu Winlink nigdy nie trafia do źródeł, testów, dokumentacji, logów ani commitów. Jest tylko w `winlink-key.txt` (ignorowany przez git) albo w zmiennej `WINLINK_KEY`.
- Nie dołączaj żadnych plików z programu VARA.
- Programy pomocnicze są przypięte do wersji w `build-app.sh`. Nie podnoś ich przy okazji innej zmiany.
- Zmiany w XaraNext idą wyłącznie jako łatka w `xara-patches/` (skrypt odrzuca zmiany w `~/xaranext`), a w Pat w `pat-patches/` (tak samo dla `~/src/pat`).
- Zachowaj licencje i `THIRD-PARTY-NOTICES.md`. Nowy komponent wymaga wpisu i tekstu licencji.
- Nie nadpisuj w całości `README.md` ani `README.pl.md`: autor redaguje je sam. Zmieniaj tylko potrzebne zdania.

## Każda zmiana widoczna dla użytkownika

1. Podnieś `VERSION` w `build-app.sh`.
2. Dodaj w `CHANGELOG.md` sekcję `## <wersja> — <RRRR-MM-DD>` (po angielsku, potem po polsku). Na tym opiera się `release.yml`.
3. Teksty interfejsu pisz jako `L("polski tekst")` i dodaj tłumaczenie w `Localization.swift`. Bez niego `LocalizationTests` nie przejdzie.
4. Uaktualnij pomoc (`HelpContent.swift`) i wiki w obu językach, jeśli zmienia się obsługa.
5. Dodaj test logiki, którą da się sprawdzić bez radia.

## Styl kodu

- Komentarze po polsku, nazwy w kodzie po angielsku.
- `AppModel` jest `@MainActor`; nowe funkcje dodawaj w rozszerzeniach `AppModel+….swift` lub w pliku danej funkcji.
- Nowe pole w `Settings` lub `RadioProfile` musi mieć wartość domyślną i `decodeIfPresent` w `init(from:)`, żeby stare ustawienia się wczytały.
- Tekst z procesów i sieci dziel przez `split(whereSeparator: \.isNewline)`: w Swifcie `\r\n` to jeden znak.
- Nie zmieniaj `@Published` w trakcie rysowania widoku.
- Skrypty mają działać w bash 3.2 z macOS.
