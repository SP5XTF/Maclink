# Third-party components / Komponenty zewnętrzne

Maclink itself is released under the MIT License (see `LICENSE`). The app bundle
(`Maclink.app`, `Maclink-<version>.dmg`) also contains the programs and libraries
listed below, unmodified except for the patches named in the table, each under its own license. Their license texts are in
`Maclink.app/Contents/Resources`. `build-app.sh` builds every one of them from the
exact source version given here.

Maclink jest na licencji MIT (plik `LICENSE`). Paczka aplikacji zawiera też poniższe
programy i biblioteki, bez zmian poza łatkami podanymi w tabeli, każdy na własnej licencji. Teksty licencji są w
`Maclink.app/Contents/Resources`; `build-app.sh` buduje każdy z dokładnie tej wersji
źródeł, która jest tu podana.

| Component | Version / source | License | In the bundle |
|---|---|---|---|
| Pat (LA5NTA) | v1.0.1 + `pat-patches/`, https://github.com/la5nta/pat | MIT | `MacOS/pat`, `Pat-LICENSE.txt` |
| XaraNext / xara (x0rro) | commit 414e4f3 + Maclink patches in `xara-patches/`, https://github.com/anelson/xara | MIT | `MacOS/xara`, `XaraNext-LICENSE.txt` |
| Hamlib | 4.7.2, https://github.com/Hamlib/Hamlib | LGPL-2.1+ (library), GPL-2.0+ (`rigctld`) | `MacOS/rigctld`, `Hamlib-*.txt` |
| VOACAP (voacapl, NTIA/ITS, J. Watson) | 0.7.5, commit c12a98b, https://github.com/jawatson/voacapl | public domain (U.S. Government work), see `VOACAP-COPYING.txt` | `MacOS/voacapl`, `Resources/itshfbc` |
| GNU Fortran runtime (libgfortran, libquadmath, libgcc) | from GCC used at build time | GPL-3.0 with GCC Runtime Library Exception 3.1 | inside `voacapl`, `Frameworks`, `GCC-*.txt` |
| Mercury (Rhizomatica) | v1.9.24, commit 1b13fab, https://github.com/Rhizomatica/mercury | GPL-3.0 (FreeDV parts LGPL-2.1) | `MacOS/mercury`, `Mercury-*.txt` |
| ION-HF (Jesse Forkum, N0JLF) | v0.1.0-alpha.6, commit 3c20228, https://github.com/jesseforkum/ion-hf | Apache-2.0 | `MacOS/ionhf`, `ION-HF-*.txt` |
| Data2G (Andrew Rodland, AA2IL) | v0.5.1, commit dc9a95a, https://github.com/arodland/Data2G | Artistic License 2.0 + Data2G Interface Exception 1.0 (ION parts Apache-2.0) | `MacOS/data2g-host`, `Data2G-*.txt` |
| ARDOP: ardopcf (Rick Muething KN6KB, John Wiseman G8BPQ, Peter LaRue AI7YN) | 1.0.4.1.3, commit 96dec85, https://github.com/pflarue/ardop, with Maclink's macOS audio layer `ardop-macos/` (MIT) | MIT | `MacOS/ardopcf`, `ARDOP-LICENSE.txt` |
| miniaudio (David Reid) | 0.11.22, https://github.com/mackron/miniaudio (also bundled in Data2G sources) | public domain or MIT-0 | inside `data2g-host` and `ardopcf`, `miniaudio-LICENSE.txt` |
| Qt 6 (Core, Network) | from Homebrew at build time, https://download.qt.io/official_releases/qt/ | LGPL-3.0 | `Frameworks/Qt*.framework`, `Qt-*.txt` |

## Source code / Kod źródłowy

Every GitHub release of Maclink has the source archives of the GPL and LGPL
components attached (Hamlib, Mercury) together with the Data2G source. The
others are available at the addresses above at the given version. Qt sources
for the version in the bundle (its number is in `Frameworks/QtCore.framework`)
are at https://download.qt.io/official_releases/qt/. The Qt libraries are
linked dynamically and can be replaced in the bundle.

Każde wydanie Maclink na GitHubie ma dołączone archiwa źródeł komponentów GPL i LGPL
(Hamlib, Mercury) oraz źródła Data2G. Pozostałe są pod adresami z tabeli, w podanej
wersji. Biblioteki Qt są dołączone dynamicznie i można je w paczce wymienić.

## Trademarks / Znaki towarowe

Winlink and VARA are names of their respective owners and are used only to
describe compatibility. Maclink is not affiliated with or endorsed by the
Winlink Development Team or by EA5HVK.
