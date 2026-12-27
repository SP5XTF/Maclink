#!/bin/bash
# Buduje Maclink.app z wbudowanymi programami Pat, XaraNext, Mercury, ION-HF, Data2G, Hamlib rigctld i VOACAP.
#
# Do budowania potrzebne są: Xcode lub Command Line Tools, Rust (cargo) i Go 1.26+.
# Użytkownik gotowej aplikacji nie potrzebuje żadnego z nich.
#
# Zmienne (opcjonalne):
#   XARA_SRC=/ścieżka      źródła XaraNext (domyślnie ~/xaranext; pobierane, jeśli ich brak)
#   PAT_SRC=/ścieżka       źródła Pat (domyślnie ~/src/pat; pobierane, jeśli ich brak)
#   DEVELOPER_ID="Developer ID Application: Imię Nazwisko (TEAMID)"
#                          podpis do dystrybucji (bez tego podpis lokalny „ad hoc”)
#   NO_OPEN=1              nie otwieraj aplikacji po zbudowaniu
set -euo pipefail
cd "$(dirname "$0")"

VERSION="1.12.2"
XARA_REPO="https://github.com/anelson/xara"
XARA_COMMIT="414e4f3403659c8f3914efd2897cb6df02f8fa72"   # XaraNext 1.0.0
XARA_SRC="${XARA_SRC:-$HOME/xaranext}"
PAT_REPO="https://github.com/la5nta/pat"
PAT_TAG="v1.0.1"
PAT_SRC="${PAT_SRC:-$HOME/src/pat}"
HAMLIB_VERSION="4.7.2"
HAMLIB_SHA256="ae1fcf2dbc80ea0786ea8f047b09399c3f7737d1930442f61a031708ed33e88f"
HAMLIB_SRC="${HAMLIB_SRC:-$HOME/src/hamlib-$HAMLIB_VERSION}"
VOACAP_COMMIT="c12a98b348c39f36f2659b8b3aa97b86284c8a1d"   # voacapl 0.7.5 (jawatson/voacapl)
VOACAP_SRC="${VOACAP_SRC:-$HOME/src/voacapl}"
MERCURY_COMMIT="1b13fab15ac477a1987b6308df7203593f1965e4"  # Mercury v1.9.24 (Rhizomatica/mercury)
MERCURY_SRC="${MERCURY_SRC:-$HOME/src/mercury}"
ION_TAG="v0.1.0-alpha.6"   # ION-HF (jesseforkum/ion-hf), commit 3c20228
ION_COMMIT="3c20228be24aa35a07593380ee78f8abb6409596"
ION_SRC="${ION_SRC:-$HOME/src/ion-hf}"
DATA2G_TAG="v0.5.1"   # Data2G (arodland/Data2G), commit dc9a95a
DATA2G_COMMIT="dc9a95a3065074e354c502674f82f81c3f5d89bd"
DATA2G_SRC="${DATA2G_SRC:-$HOME/src/Data2G}"
ARDOP_TAG="1.0.4.1.3"   # ardopcf (pflarue/ardop), dźwięk na macOS z ardop-macos/ (Maclink)
ARDOP_COMMIT="96dec85fc96d7e6d3dd90379fd809ba6cf83b6cc"
ARDOP_SRC="${ARDOP_SRC:-$HOME/src/ardop}"
MINIAUDIO_TAG="0.11.22"
MINIAUDIO_SRC="${MINIAUDIO_SRC:-$HOME/src/miniaudio}"
# Repozytorium GitHub („właściciel/nazwa”), z którego aplikacja sprawdza nowe wydania.
# W GitHub Actions ustawiane automatycznie; lokalnie brane z „git remote origin”,
# a bez niego domyślnie SP5XTF/Maclink.
if [ -z "${GITHUB_REPO:-}" ]; then
    GITHUB_REPO="$(git remote get-url origin 2>/dev/null | sed -E 's#^.*github\.com[:/]##; s#\.git$##')" || true
fi
case "${GITHUB_REPO:-}" in
    */*) ;;
    *) GITHUB_REPO="SP5XTF/Maclink" ;;
esac

# Klucz programu Winlink do zamawiania listy bramek przez radio, wbudowywany do
# aplikacji przy budowaniu. Źródło (po kolei): zmienna WINLINK_KEY, plik
# winlink-key.txt obok skryptu. Trzymaj ten plik poza repozytorium (jest w
# .gitignore) — klucz NIE trafia do źródeł, tylko do zbudowanego .dmg.
# Pusty = aplikacja prosi użytkownika o własny klucz w Ustawieniach.
WINLINK_KEY="${WINLINK_KEY:-}"
if [ -z "$WINLINK_KEY" ] && [ -f "winlink-key.txt" ]; then
    WINLINK_KEY="$(tr -d ' \t\r\n' < winlink-key.txt)"
fi
if [ -n "$WINLINK_KEY" ]; then
    echo "Klucz Winlink: wbudowany w aplikację"
else
    echo "Klucz Winlink: brak — użytkownik wpisze własny w Ustawieniach"
fi

if [ -f "$HOME/.cargo/env" ]; then
    # shellcheck disable=SC1091
    source "$HOME/.cargo/env"
fi
command -v cargo >/dev/null 2>&1 || { echo "Brak cargo (Rust): https://rustup.rs" >&2; exit 1; }
command -v go >/dev/null 2>&1 || { echo "Brak Go 1.26+: https://go.dev/dl/ albo brew install go" >&2; exit 1; }

# --- Maclink ---
swift build -c release
BIN_DIR="$(swift build -c release --show-bin-path)"

APP="build/Maclink.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/Maclink" "$APP/Contents/MacOS/Maclink"

# --- XaraNext ---
if [ ! -d "$XARA_SRC/.git" ]; then
    echo "Pobieram XaraNext do $XARA_SRC"
    git clone "$XARA_REPO" "$XARA_SRC"
    git -C "$XARA_SRC" fetch origin pull/1/head:xaranext
    git -C "$XARA_SRC" checkout "$XARA_COMMIT"
fi
# Wersja z XARA_COMMIT plus łatki Maclinka (xara-patches/): przechwytywanie przez AUHAL,
# gdy wejście AudioQueue nie startuje (CoreAudio error -66681 na części Maców).
if ! git -C "$XARA_SRC" cat-file -e "$XARA_COMMIT^{commit}" 2>/dev/null; then
    git -C "$XARA_SRC" fetch origin pull/1/head:xaranext
fi
git -C "$XARA_SRC" checkout -q -f "$XARA_COMMIT"
for patch in "$(pwd)/xara-patches/"*.patch; do
    [ -e "$patch" ] || continue
    echo "Łatka XaraNext: $(basename "$patch")"
    git -C "$XARA_SRC" apply "$patch"
done
echo "Buduję XaraNext ($(git -C "$XARA_SRC" rev-parse --short HEAD) + łatki Maclinka)"
(cd "$XARA_SRC" && cargo build --release)
cp "$XARA_SRC/target/release/xara" "$APP/Contents/MacOS/xara"
cp "$XARA_SRC/LICENSE" "$APP/Contents/Resources/XaraNext-LICENSE.txt"

# --- Pat ---
if [ ! -d "$PAT_SRC/.git" ]; then
    echo "Pobieram Pat do $PAT_SRC"
    mkdir -p "$(dirname "$PAT_SRC")"
    git clone "$PAT_REPO" "$PAT_SRC"
fi
git -C "$PAT_SRC" fetch --tags --quiet
# Wersja z PAT_TAG plus łatki Maclinka (pat-patches/): znak z „-T” w sesjach radio-only.
# Jak przy XaraNext, lokalne zmiany w $PAT_SRC są odrzucane.
git -C "$PAT_SRC" checkout --quiet -f "$PAT_TAG"
for patch in "$(pwd)/pat-patches/"*.patch; do
    [ -e "$patch" ] || continue
    echo "Łatka Pat: $(basename "$patch")"
    git -C "$PAT_SRC" apply "$patch"
done
echo "Buduję Pat $PAT_TAG + łatki Maclinka"
(cd "$PAT_SRC" && bash make.bash)
cp "$PAT_SRC/pat" "$APP/Contents/MacOS/pat"
cp "$PAT_SRC/LICENSE" "$APP/Contents/Resources/Pat-LICENSE.txt"

# --- Ikona ---
ICONSET="build/AppIcon.iconset"
rm -rf "$ICONSET"
mkdir -p "$ICONSET"
for size in 16 32 128 256 512; do
    sips -z "$size" "$size" Resources/AppIcon.png --out "$ICONSET/icon_${size}x${size}.png" >/dev/null
    double=$((size * 2))
    sips -z "$double" "$double" Resources/AppIcon.png --out "$ICONSET/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"
rm -rf "$ICONSET"

# --- VOACAP (prognoza propagacji dla listy bramek) ---
# Fortran: potrzebny gfortran tylko na komputerze, na którym budujemy (brew install gcc).
# Biblioteki Fortrana wkompilowujemy statycznie albo dokładamy do aplikacji,
# więc użytkownik niczego nie instaluje.
FC="$(command -v gfortran || ls /opt/homebrew/bin/gfortran-* /usr/local/bin/gfortran-* 2>/dev/null | sort -V | tail -1 || true)"
if [ -z "$FC" ]; then
    echo "BŁĄD: brak kompilatora Fortran (gfortran) do zbudowania VOACAP. Zainstaluj: brew install gcc" >&2
    exit 1
fi
if [ ! -x "$VOACAP_SRC/src/voacapw/voacapl" ]; then
    if [ ! -d "$VOACAP_SRC/.git" ]; then
        mkdir -p "$(dirname "$VOACAP_SRC")"
        git clone https://github.com/jawatson/voacapl "$VOACAP_SRC"
    fi
    git -C "$VOACAP_SRC" checkout -q "$VOACAP_COMMIT"
    echo "Buduję VOACAP ($(basename "$FC"))"
    # Kompilacja szeregowa: przy równoległej brakuje modułów Fortrana między katalogami.
    # Flagi statycznego łączenia tylko dla Fortranu (FFLAGS/FCFLAGS): w LDFLAGS trafiłyby
    # też do testu kompilatora C (clang ich nie zna) i configure by się nie powiódł.
    (cd "$VOACAP_SRC" && FC="$FC" F77="$FC" \
        FFLAGS="-O2 -static-libgfortran -static-libgcc" \
        FCFLAGS="-O2 -static-libgfortran -static-libgcc" \
        ./configure >/dev/null && make >/dev/null)
fi
cp "$VOACAP_SRC/src/voacapw/voacapl" "$APP/Contents/MacOS/voacapl"

# Dane modelu: współczynniki zamienione na pliki binarne, bez źródeł i narzędzi.
VOA_DATA="$APP/Contents/Resources/itshfbc"
rm -rf "$VOA_DATA"
mkdir -p "$VOA_DATA"
for d in coeffs antennas database areadata area_inv run; do
    cp -R "$VOACAP_SRC/voacapl/itshfbc/$d" "$VOA_DATA/"
done
for t in coeffbin coefbinw fof2bin fof2binw; do
    "$VOACAP_SRC/voacapl/itshfbc/coeffs/$t" "$VOA_DATA/coeffs" >/dev/null
done
(cd "$VOA_DATA/coeffs" && rm -f *.asc *.f *.o Makefile* coeffbin coefbinw fof2bin fof2binw)
cp "$VOACAP_SRC/COPYING" "$APP/Contents/Resources/VOACAP-COPYING.txt"
# Biblioteki uruchomieniowe GNU Fortran (statycznie w voacapl i w Frameworks): GPL-3 z wyjątkiem GCC.
cp licenses/GPL-3.0.txt "$APP/Contents/Resources/GCC-GPL-3.0.txt"
cp licenses/GCC-RUNTIME-EXCEPTION-3.1.txt "$APP/Contents/Resources/GCC-RUNTIME-EXCEPTION-3.1.txt"

# Biblioteki spoza systemu (np. z Homebrew), jeśli nie dało się ich wkompilować statycznie:
# kopiujemy do Contents/Frameworks i przepinamy ścieżki.
mkdir -p "$APP/Contents/Frameworks"
for lib in $(otool -L "$APP/Contents/MacOS/voacapl" | awk 'NR>1 {print $1}' | grep -E '^/(opt|usr/local)/' || true); do
    name="$(basename "$lib")"
    cp "$lib" "$APP/Contents/Frameworks/$name"
    chmod u+w "$APP/Contents/Frameworks/$name"
    install_name_tool -id "@rpath/$name" "$APP/Contents/Frameworks/$name"
    install_name_tool -change "$lib" "@executable_path/../Frameworks/$name" "$APP/Contents/MacOS/voacapl"
    # Zależności między samymi bibliotekami Fortrana (libgfortran → libquadmath, libgcc_s).
    for dep in $(otool -L "$APP/Contents/Frameworks/$name" | awk 'NR>1 {print $1}' | grep -E '^/(opt|usr/local)/' || true); do
        dname="$(basename "$dep")"
        [ -f "$APP/Contents/Frameworks/$dname" ] || { cp "$dep" "$APP/Contents/Frameworks/$dname"; chmod u+w "$APP/Contents/Frameworks/$dname"; }
        install_name_tool -change "$dep" "@loader_path/$dname" "$APP/Contents/Frameworks/$name"
    done
done
if otool -L "$APP/Contents/MacOS/voacapl" | awk 'NR>1 {print $1}' | grep -qE '^/(opt|usr/local)/'; then
    echo "BŁĄD: voacapl nadal zależy od bibliotek spoza aplikacji:" >&2
    otool -L "$APP/Contents/MacOS/voacapl" >&2
    exit 1
fi
rmdir "$APP/Contents/Frameworks" 2>/dev/null || true

# --- Mercury (modem HF Rhizomatica, interfejs w stylu VARA) ---
# Mercury ma w repozytorium własną, statyczną bibliotekę Hamlib dla macOS, więc nie potrzebuje
# niczego z Homebrew. Budujemy sam program „mercury” (bez okna Fyne).
if [ ! -x "$MERCURY_SRC/mercury" ]; then
    if [ ! -d "$MERCURY_SRC/.git" ]; then
        mkdir -p "$(dirname "$MERCURY_SRC")"
        git clone https://github.com/Rhizomatica/mercury "$MERCURY_SRC"
    fi
    git -C "$MERCURY_SRC" fetch -q --tags origin || true
    git -C "$MERCURY_SRC" checkout -q "$MERCURY_COMMIT"
    echo "Buduję Mercury"
    (cd "$MERCURY_SRC" && make -j"$(sysctl -n hw.ncpu)" CC=clang >/dev/null)
fi
cp "$MERCURY_SRC/mercury" "$APP/Contents/MacOS/mercury"
cp "$MERCURY_SRC/LICENSE" "$APP/Contents/Resources/Mercury-LICENSE.txt"
[ -f "$MERCURY_SRC/LICENSE-freedv" ] && cp "$MERCURY_SRC/LICENSE-freedv" "$APP/Contents/Resources/Mercury-LICENSE-freedv.txt"
if otool -L "$APP/Contents/MacOS/mercury" | awk 'NR>1 {print $1}' | grep -qE '^/(opt|usr/local)/'; then
    echo "BŁĄD: mercury zależy od bibliotek spoza aplikacji:" >&2
    otool -L "$APP/Contents/MacOS/mercury" >&2
    exit 1
fi

# --- ION-HF (modem HF N0JLF, interfejs w stylu VARA; program z własnym oknem) ---
if [ ! -x "$ION_SRC/target/release/ionhf" ]; then
    if [ ! -d "$ION_SRC/.git" ]; then
        mkdir -p "$(dirname "$ION_SRC")"
        git clone https://github.com/jesseforkum/ion-hf "$ION_SRC"
    fi
    git -C "$ION_SRC" fetch -q --tags origin || true
    git -C "$ION_SRC" checkout -q "$ION_COMMIT"
    echo "Buduję ION-HF $ION_TAG"
    (cd "$ION_SRC" && cargo build --release -p ionhf)
fi
cp "$ION_SRC/target/release/ionhf" "$APP/Contents/MacOS/ionhf"
cp "$ION_SRC/LICENSE" "$APP/Contents/Resources/ION-HF-LICENSE.txt"
cp "$ION_SRC/NOTICE" "$APP/Contents/Resources/ION-HF-NOTICE.txt"

# --- Data2G (modem HF AA2IL; data2g-host bez okna, C++/Qt Core + Network, dźwięk miniaudio) ---
# Do budowania potrzebne: brew install qt cmake. Biblioteki Qt i Hamlib, których używa
# data2g-host, trafiają do Contents/Frameworks, więc użytkownik niczego nie instaluje.
QT_PREFIX="$(brew --prefix qt 2>/dev/null || true)"
if [ -z "$QT_PREFIX" ] || [ ! -x "$QT_PREFIX/bin/macdeployqt" ] || ! command -v cmake >/dev/null; then
    echo "BŁĄD: do zbudowania modemu Data2G potrzebne są Qt i CMake. Zainstaluj: brew install qt cmake" >&2
    exit 1
fi
# Dźwięk przez miniaudio (CoreAudio), jak w oficjalnych wydaniach Data2G na macOS. Z Qt Multimedia
# na macOS modem kluczował nadajnik, ale nie wysyłał dźwięku. Nowy katalog wymusza przebudowę.
D2G_BUILD="$DATA2G_SRC/native/build-maclink-miniaudio"
if [ ! -x "$D2G_BUILD/data2g-host" ]; then
    if [ ! -d "$DATA2G_SRC/.git" ]; then
        mkdir -p "$(dirname "$DATA2G_SRC")"
        git clone https://github.com/arodland/Data2G "$DATA2G_SRC"
    fi
    git -C "$DATA2G_SRC" fetch -q --tags origin || true
    git -C "$DATA2G_SRC" checkout -q "$DATA2G_COMMIT"
    echo "Buduję Data2G $DATA2G_TAG"
    GEN=()
    if command -v ninja >/dev/null; then GEN=(-G Ninja); fi
    # macOS ma bash 3.2: pusta tablica przy „set -u” jest „unbound”, stąd zapis ${GEN[@]+…}.
    cmake -S "$DATA2G_SRC/native" -B "$D2G_BUILD" ${GEN[@]+"${GEN[@]}"} \
        -DCMAKE_BUILD_TYPE=Release -DCMAKE_PREFIX_PATH="$QT_PREFIX" \
        -DDATA2G_BUILD_HOST=ON -DDATA2G_BUILD_GUI=OFF \
        -DDATA2G_BUILD_QTAUDIO=ON -DDATA2G_AUDIO_BACKEND=miniaudio -DDATA2G_BUILD_RIG=ON \
        -DDATA2G_BUILD_TESTS=OFF -DDATA2G_BUILD_PYMODULE=OFF >/dev/null
    cmake --build "$D2G_BUILD" --target data2g-host -j "$(sysctl -n hw.ncpu)" >/dev/null
fi
D2G_BIN="$(find "$D2G_BUILD" -name data2g-host -type f -perm -u+x | head -1)"
cp "$D2G_BIN" "$APP/Contents/MacOS/data2g-host"
chmod u+w "$APP/Contents/MacOS/data2g-host"
for f in LICENSE LICENSE_exception LICENSE_ion; do
    cp "$DATA2G_SRC/$f" "$APP/Contents/Resources/Data2G-$f.txt"
done
mkdir -p "$APP/Contents/Frameworks"
install_name_tool -add_rpath "@executable_path/../Frameworks" "$APP/Contents/MacOS/data2g-host" 2>/dev/null || true
# Hamlib Data2G (biblioteka współdzielona z jego katalogu budowania), jeśli jest używana.
for lib in $(otool -L "$APP/Contents/MacOS/data2g-host" | awk 'NR>1 {print $1}' | grep -i hamlib || true); do
    name="$(basename "$lib")"
    src="$(find "$DATA2G_SRC/native" -name "$name" -type f 2>/dev/null | head -1)"
    [ -z "$src" ] && src="$(find "$DATA2G_SRC/native" -name "$name" 2>/dev/null | head -1)"
    if [ -n "$src" ]; then
        cp -L "$src" "$APP/Contents/Frameworks/$name"
        chmod u+w "$APP/Contents/Frameworks/$name"
        install_name_tool -id "@rpath/$name" "$APP/Contents/Frameworks/$name"
        install_name_tool -change "$lib" "@rpath/$name" "$APP/Contents/MacOS/data2g-host"
    fi
done
# Biblioteki Qt (QtCore, QtNetwork…) dołącza narzędzie Qt. Qt jest na LGPL-3.
cp licenses/LGPL-3.0.txt "$APP/Contents/Resources/Qt-LGPL-3.0.txt"
cp licenses/GPL-3.0.txt "$APP/Contents/Resources/Qt-GPL-3.0.txt"
"$QT_PREFIX/bin/macdeployqt" "$APP" -executable="$APP/Contents/MacOS/data2g-host" -always-overwrite >/dev/null
if otool -L "$APP/Contents/MacOS/data2g-host" | awk 'NR>1 {print $1}' | grep -qE '^/(opt|usr/local|Users)/'; then
    echo "BŁĄD: data2g-host zależy od bibliotek spoza aplikacji:" >&2
    otool -L "$APP/Contents/MacOS/data2g-host" >&2
    exit 1
fi

# --- ARDOP (ardopcf) ---
# ardopcf ma dźwięk tylko dla Linuksa (ALSA) i Windows. Maclink dokłada plik ardop-macos/MacSound.c
# (ALSASound.c przeniesiony na miniaudio → CoreAudio); reszta kodu ardopcf bez zmian.
ARDOP_STAMP="$ARDOP_SRC/.maclink-$(cat ardop-macos/MacSound.c ardop-macos/mac_audio.c ardop-macos/mac_audio.h | shasum | cut -c1-12)"
if [ ! -x "$ARDOP_SRC/ardopcf" ] || [ ! -f "$ARDOP_STAMP" ]; then
    if [ ! -d "$ARDOP_SRC/.git" ]; then
        mkdir -p "$(dirname "$ARDOP_SRC")"
        git clone https://github.com/pflarue/ardop "$ARDOP_SRC"
    fi
    git -C "$ARDOP_SRC" fetch -q --tags origin || true
    git -C "$ARDOP_SRC" checkout -q -f "$ARDOP_COMMIT"
    if [ ! -f "$MINIAUDIO_SRC/miniaudio.h" ]; then
        rm -rf "$MINIAUDIO_SRC"
        git clone -q --depth 1 --branch "$MINIAUDIO_TAG" https://github.com/mackron/miniaudio "$MINIAUDIO_SRC"
    fi
    echo "Buduję ARDOP (ardopcf $ARDOP_TAG) dla macOS"
    # zf_log w ardopcf (bufor 4000 B) sprawdza, czy bufor mieści się w PIPE_BUF; na Linuksie to
    # 4096, na macOS 512. Sprawdzenie dotyczy tylko niepodzielnego zapisu do potoku, którego
    # ardopcf nie używa (dziennik idzie do pliku i na konsolę), więc je wyłączamy.
    sed -i '' 's|STATIC_ASSERT(buf_sz_less_than_pipe_buf, ZF_LOG_BUF_SZ <= PIPE_BUF);|/* Maclink: macOS PIPE_BUF = 512 */|' \
        "$ARDOP_SRC/lib/zf_log/zf_log/zf_log.c"
    mkdir -p "$ARDOP_SRC/src/darwin"
    cp ardop-macos/MacSound.c ardop-macos/mac_audio.c ardop-macos/mac_audio.h "$MINIAUDIO_SRC/miniaudio.h" "$ARDOP_SRC/src/darwin/"
    make -C "$ARDOP_SRC" clean >/dev/null 2>&1 || true
    rm -f "$ARDOP_SRC"/src/darwin/*.o "$ARDOP_SRC"/.maclink-*
    # Starszy kod ardopcf ma niejawne konwersje wskaźników, które nowy clang traktuje jako błędy.
    make -C "$ARDOP_SRC" -j "$(sysctl -n hw.ncpu)" ardopcf CC=clang \
        CFLAGS="-O2 -MMD -w -Wno-int-conversion -Wno-incompatible-pointer-types -Wno-incompatible-function-pointer-types" \
        CPPFLAGS="-Isrc -Ilib -Isrc/darwin" \
        OBJS_LIN="src/darwin/MacSound.o src/darwin/mac_audio.o src/linux/LinSerial.o" \
        LDFLAGS="" LDLIBS="-lm -lpthread -framework CoreFoundation -framework CoreAudio -framework AudioToolbox" >/dev/null
    touch "$ARDOP_STAMP"
fi
cp "$ARDOP_SRC/ardopcf" "$APP/Contents/MacOS/ardopcf"
cp "$ARDOP_SRC/LICENSE" "$APP/Contents/Resources/ARDOP-LICENSE.txt"
cp "$MINIAUDIO_SRC/LICENSE" "$APP/Contents/Resources/miniaudio-LICENSE.txt" 2>/dev/null || true

# --- Hamlib (rigctld) ---
# rigctld budujemy statycznie, bez libusb i readline, więc nie potrzebuje bibliotek spoza systemu.
if [ ! -x "$HAMLIB_SRC/tests/rigctld" ]; then
    mkdir -p "$(dirname "$HAMLIB_SRC")"
    TARBALL="$(dirname "$HAMLIB_SRC")/hamlib-$HAMLIB_VERSION.tar.gz"
    if [ ! -f "$TARBALL" ]; then
        echo "Pobieram Hamlib $HAMLIB_VERSION"
        curl -fL -o "$TARBALL" "https://github.com/Hamlib/Hamlib/releases/download/$HAMLIB_VERSION/hamlib-$HAMLIB_VERSION.tar.gz"
    fi
    echo "$HAMLIB_SHA256  $TARBALL" | shasum -a 256 -c -
    tar xzf "$TARBALL" -C "$(dirname "$HAMLIB_SRC")"
    echo "Buduję Hamlib $HAMLIB_VERSION"
    (cd "$HAMLIB_SRC" && ./configure --disable-shared --enable-static \
        --without-libusb --without-readline --without-indi --without-cxx-binding \
        --disable-html-matrix --disable-winradio >/dev/null \
        && make -j"$(sysctl -n hw.ncpu)" >/dev/null)
fi
cp "$HAMLIB_SRC/tests/rigctld" "$APP/Contents/MacOS/rigctld"
cp "$HAMLIB_SRC/LICENSE" "$APP/Contents/Resources/Hamlib-LICENSE.txt"
cp "$HAMLIB_SRC/COPYING" "$APP/Contents/Resources/Hamlib-COPYING-GPL.txt"
cp "$HAMLIB_SRC/COPYING.LIB" "$APP/Contents/Resources/Hamlib-COPYING-LGPL.txt"
cp LICENSE "$APP/Contents/Resources/Maclink-LICENSE.txt"
cp THIRD-PARTY-NOTICES.md "$APP/Contents/Resources/THIRD-PARTY-NOTICES.md"

# --- Info.plist ---
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>
    <string>Maclink</string>
    <key>CFBundleDisplayName</key>
    <string>Maclink</string>
    <key>CFBundleIdentifier</key>
    <string>pl.sp5xtf.maclink</string>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleLocalizations</key>
    <array>
        <string>en</string>
        <string>pl</string>
    </array>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleExecutable</key>
    <string>Maclink</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${VERSION}</string>
    <key>CFBundleVersion</key>
    <string>${VERSION}</string>
    <key>MaclinkGitHubRepository</key>
    <string>${GITHUB_REPO}</string>
    <key>MaclinkWinlinkKey</key>
    <string>${WINLINK_KEY}</string>
    <key>NSHumanReadableCopyright</key>
    <string>© 2026 Tomasz SP5XTF</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
    <key>NSMicrophoneUsageDescription</key>
    <string>The modem receives sound from the radio through the audio input.</string>
    <key>NSLocationUsageDescription</key>
    <string>A Winlink position report can use the location of this Mac.</string>
</dict>
</plist>
PLIST

# Języki programu. Według tych katalogów macOS dobiera język standardowych menu i pytań
# o zgodę; dla systemu w innym języku niż polski i angielski bierze angielski (region wyżej).
mkdir -p "$APP/Contents/Resources/en.lproj" "$APP/Contents/Resources/pl.lproj"
cat > "$APP/Contents/Resources/en.lproj/InfoPlist.strings" <<'STRINGS'
"NSMicrophoneUsageDescription" = "The modem receives sound from the radio through the audio input.";
"NSLocationUsageDescription" = "A Winlink position report can use the location of this Mac.";
STRINGS
cat > "$APP/Contents/Resources/pl.lproj/InfoPlist.strings" <<'STRINGS'
"NSMicrophoneUsageDescription" = "Modem odbiera dźwięk z radia przez wejście audio.";
"NSLocationUsageDescription" = "Raport pozycji Winlink może użyć położenia tego Maca.";
STRINGS

# --- Podpis ---
# Programy pomocnicze podpisujemy przed całą aplikacją.
if [ -n "${DEVELOPER_ID:-}" ]; then
    SIGN=(codesign --force --timestamp --options runtime --sign "$DEVELOPER_ID")
else
    SIGN=(codesign --force --sign -)
fi
"${SIGN[@]}" --entitlements Maclink.entitlements "$APP/Contents/MacOS/xara"
"${SIGN[@]}" "$APP/Contents/MacOS/pat"
"${SIGN[@]}" "$APP/Contents/MacOS/rigctld"
for lib in "$APP"/Contents/Frameworks/*.dylib "$APP"/Contents/Frameworks/*.framework "$APP"/Contents/PlugIns/*/*.dylib; do
    if [ -e "$lib" ]; then "${SIGN[@]}" "$lib"; fi
done
"${SIGN[@]}" "$APP/Contents/MacOS/voacapl"
"${SIGN[@]}" --entitlements Maclink.entitlements "$APP/Contents/MacOS/mercury"
"${SIGN[@]}" --entitlements Maclink.entitlements "$APP/Contents/MacOS/ionhf"
"${SIGN[@]}" --entitlements Maclink.entitlements "$APP/Contents/MacOS/data2g-host"
"${SIGN[@]}" --entitlements Maclink.entitlements "$APP/Contents/MacOS/ardopcf"
"${SIGN[@]}" --entitlements Maclink.entitlements "$APP"
codesign --verify --strict "$APP"

echo "Gotowe: $(pwd)/$APP"

# --- Obraz dysku .dmg ---
# Zawsze razem z aplikacją: build/Maclink-<wersja>.dmg (aplikacja + skrót do Programów).
# NO_DMG=1 pomija ten krok (używa go build-dmg.sh, który robi .dmg sam, z podpisem i notaryzacją).
if [ "${NO_DMG:-0}" != "1" ]; then
    DMG="build/Maclink-${VERSION}.dmg"
    STAGE="build/dmg"
    rm -rf "$STAGE" "$DMG"
    mkdir -p "$STAGE"
    cp -R "$APP" "$STAGE/"
    ln -s /Applications "$STAGE/Applications"
    hdiutil create -volname "Maclink ${VERSION}" -srcfolder "$STAGE" -ov -format UDZO "$DMG" >/dev/null
    rm -rf "$STAGE"
    if [ -n "${DEVELOPER_ID:-}" ]; then
        codesign --force --timestamp --sign "$DEVELOPER_ID" "$DMG"
    fi
    echo "Gotowe: $(pwd)/$DMG"
fi

if [ "${NO_OPEN:-0}" != "1" ]; then
    open "$APP"
fi
