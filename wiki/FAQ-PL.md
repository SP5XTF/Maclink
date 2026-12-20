# FAQ

**Czy to VARA?** Nie. Maclink używa XaraNext, niezależnego modemu zgodnego
z VARA, niezwiązanego z EA5HVK.

**Czy przestanie działać 1 stycznia 2027?** VARA HF 4.9.3 i FM 4.4.3 wycofały
planowaną zmianę kluczowania i są zgodne wstecz; Maclink zostaje przy obecnym
kluczowaniu. Przyszłe wersje VARA mogą to zmienić.

**Dlaczego znikają polskie znaki?** Winlink przesyła tekst w ISO-8859-1.

**Czy mogę używać też samodzielnego Pat?** Tak. Maclink ma własną konfigurację
Pat, ale wspólną skrzynkę, więc oba programy widzą te same wiadomości.

**Komputery z procesorem Intel?** Nieobsługiwane (tylko Apple silicon).

**Jakie radia działają?** Sprawdzone: FT-710 (KF, z FT-710 Control albo
wbudowanym Hamlib), IC-706MKIIG (FM), IC-9700 (FM). Inne obsługiwane przez
Hamlib powinny działać — prosimy o raporty w Issues.

**Czy czat działa z VarAC?** Nie. Protokół VarAC jest zamknięty. Czat Maclinka
rozmawia z innym Maclinkiem albo z tekstowym terminalem VARA. Zobacz [Czat](Czat).

**Czy mogę używać ARDOP?** Tak, wybierz *ARDOP (ardopcf)* jako modem
w profilu KF. To modem eksperymentalny; zobacz [Modemy](Modemy).

**Czy Maclink sam się aktualizuje?** Informuje o nowej wersji (raz na dobę,
GitHub Releases) i otwiera pobieranie; aplikację w Aplikacjach zastępujesz
sam. Zobacz [Powiadomienia i aktualizacje](Powiadomienia-i-aktualizacje).

**Czy Maclink wysyła coś poza ruchem Winlink?** Tylko codzienne sprawdzenie
aktualizacji na GitHubie (można wyłączyć), pobranie listy bramek z winlink.org
przez Pat, gdy o to poprosisz, i sprawdzenie konta w Winlink przy logowaniu.

**Radio odbiera, a modem pokazuje −120 dBFS.** Radio w trybie DATA nie wysyła
dźwięku na USB — FT-710: użyj presetu dla emisji cyfrowych z dźwiękiem przez
USB z tyłu. Zobacz [Rozwiązywanie problemów](Rozwiazywanie-problemow).
