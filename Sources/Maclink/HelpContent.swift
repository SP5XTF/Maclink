import Foundation

/// Fragment tekstu pomocy.
enum HelpBlock: Equatable {
    case paragraph(String)
    case heading(String)
    case bullets([String])
    case note(String)
}

/// Temat pomocy. Identyfikator jest wspólny dla obu języków.
struct HelpTopic: Identifiable, Equatable {
    let id: String
    let icon: String
    let title: String
    let blocks: [HelpBlock]
}

/// Treść pomocy po polsku i po angielsku.
enum HelpContent {
    static func topics(english: Bool) -> [HelpTopic] {
        english ? en : pl
    }

    // MARK: - Polski

    static let pl: [HelpTopic] = [
        HelpTopic(id: "start", icon: "flag", title: "Pierwsze kroki", blocks: [
            .paragraph("Maclink to klient poczty Winlink dla macOS. Wiadomości wymienia przez radio (VARA HF albo VARA FM) lub przez internet. W aplikacji są już wbudowane Pat, czyli program obsługujący pocztę Winlink, i modem XaraNext, więc niczego nie trzeba instalować osobno."),
            .heading("Przed pierwszym połączeniem"),
            .bullets([
                "Przy pierwszym uruchomieniu podaj znak, lokator i hasło Winlink albo załóż nowe konto (zob. „Konto Winlink”).",
                "Ustaw sterowanie radiem: uruchom program z serwerem CAT, np. FT-710 Control z włączonym CAT Share i opcją „Pozwól na PTT”, albo wybierz w profilu wbudowany Hamlib.",
                "W Ustawieniach wybierz profil radia i ustaw jego wejście i wyjście audio.",
                "W „Stacje RMS” pobierz listę bramek, wybierz stację i kliknij „Połącz”.",
            ]),
            .paragraph("Przy pierwszym połączeniu radiowym macOS zapyta o dostęp do mikrofonu. Trzeba się zgodzić, bo modem odbiera dźwięk z radia przez wejście audio."),
        ]),
        HelpTopic(id: "account", icon: "person.crop.circle", title: "Konto Winlink", blocks: [
            .paragraph("Konto konfiguruje się w Ustawieniach → Konto Winlink. Hasło jest przechowywane w pęku kluczy macOS, a nie w pliku."),
            .heading("Mam konto"),
            .paragraph("Podaj znak, lokator (np. KO02md) i hasło. Maclink sprawdzi je w systemie Winlink, co wymaga internetu. Bez internetu można zapisać hasło bez sprawdzenia."),
            .heading("Nowe konto"),
            .paragraph("Wybierz „Załóż nowe konto”, podaj hasło (6–12 znaków) i e-mail do odzyskiwania hasła, a następnie zaakceptuj warunki Winlink. Jeśli na Macu jest już skonfigurowany samodzielny Pat, jego dane można wczytać jednym przyciskiem."),
            .heading("Zmiana hasła"),
            .bullets([
                "Zmień hasło na stronie winlink.org: zaloguj się i zmień je w zakładce My Account (albo w programie Winlink Express).",
                "W Maclink wybierz „Zmień hasło…” i wpisz nowe hasło. Maclink je sprawdzi i zapisze.",
                "Nowe hasło może zacząć działać dopiero po kilku minutach. Jeśli sprawdzenie się nie uda, odczekaj i spróbuj ponownie.",
            ]),
            .paragraph("E-mail do odzyskiwania hasła można odczytać i zmienić w tej samej sekcji. Powinien to być adres spoza Winlink."),
        ]),
        HelpTopic(id: "profiles", icon: "radio", title: "Profile radiowe", blocks: [
            .paragraph("Profil to komplet ustawień jednego radia: serwer CAT, karta dźwiękowa, sposób kluczowania PTT i rodzaj łączności. Profil zmienia się przełącznikiem na pasku narzędzi; za nim zmieniają się strojenie, modem, lista bramek i stacja domyślna."),
            .heading("Sterowanie CAT"),
            .bullets([
                "Zewnętrzny serwer CAT: Maclink łączy się z gotowym serwerem zgodnym z Hamlib rigctld, np. CAT Share w FT-710 Control. Radio może wtedy jednocześnie obsługiwać inny program.",
                "Hamlib (wbudowany): Maclink sam steruje radiem przez port szeregowy. Wybierz model z listy (ponad 300 radiotelefonów), port, prędkość i sposób PTT. rigctld działa tylko w czasie połączenia, a port szeregowy nie może być wtedy zajęty przez inny program.",
            ]),
            .heading("Rodzaj łączności"),
            .bullets([
                "VARA HF: radio w trybie DATA-U (PKTUSB) albo USB, pasmo modemu 500, 2300 albo 2750 Hz.",
                "VARA FM: radio w trybie FM albo DATA-FM, modem wąski (narrow) albo szeroki (wide), bramki na 2 m, 70 cm, 6 m i 10 m.",
            ]),
            .heading("Modem"),
            .paragraph("Profil VARA HF może używać modemu XaraNext (zgodnego z VARA), Mercury, ION-HF albo Data2G. Mercury, ION-HF i Data2G łączą się wyłącznie z bramkami tego samego modemu (kody usługi MERCURY, IONHF i DATA2G, np. YO4CIL-3, YO4CIL-6 i YO4CIL-5), a lista bramek pokazuje wtedy właśnie je. Wodospad i wskaźniki Maclink działają tylko z XaraNext; ION-HF pokazuje własny wodospad w małym oknie. Stan połączenia widać na pasku stanu dla wszystkich modemów."),
            .heading("Tryb radia"),
            .paragraph("Dla VARA HF wybierz DATA-U (PKTUSB), jeśli radio ma tryb danych; to najlepsze ustawienie, bo radio bierze wtedy dźwięk z wejścia danych i odcina mikrofon. Radia bez trybu danych, np. IC-706MKIIG na KF, pracują w zwykłym USB: odłącz wtedy lub wycisz mikrofon, wyłącz kompresor i ustaw szeroki filtr nadawania. Dla VARA FM wybierz FM albo DATA-FM (PKTFM), jeśli radio ma taki tryb."),
            .paragraph("Filtr odbiornika (HF): „według pasma modemu” ustawia zwykły filtr radia dla modemu 500 Hz i 3000 Hz dla szerszych. „Nie zmieniaj filtra” zostawia filtr z radia; musi być szerszy niż pasmo modemu."),
            .heading("PTT"),
            .bullets([
                "Przez serwer CAT: modem wysyła polecenie nadawania do serwera CAT (zgodnego z Hamlib rigctld), a ten kluczuje radio po swojemu, np. poleceniem CAT albo linią RTS.",
                "VOX: radio przechodzi na nadawanie samo, gdy słyszy dźwięk z modemu.",
            ]),
            .heading("Przykłady"),
            .bullets([
                "Yaesu FT-710 z FT-710 Control: serwer CAT 127.0.0.1:4532, audio „USB Audio Device”, PTT przez serwer CAT.",
                "Icom IC-706MKIIG z programem CAT: serwer CAT 127.0.0.1:4599, PTT przez serwer CAT (program kluczuje linią RTS), audio z karty dźwiękowej podłączonej do radia, na KF tryb USB.",
                "Icom IC-9700 z wbudowanym Hamlib: model 3081, port /dev/cu.usbserial-…20, 115200, PTT przez CAT, tryb DATA-FM, audio „USB Audio CODEC”. Modem bywa przekonany, że kanał jest zajęty; wtedy pomaga opcja „Łącz bez czekania na wolny kanał”.",
            ]),
            .note("Serwer CAT powinien nasłuchiwać tylko na tym komputerze (127.0.0.1). Dostęp z sieci lokalnej pozwala każdemu w sieci włączyć nadajnik."),
        ]),
        HelpTopic(id: "stations", icon: "antenna.radiowaves.left.and.right", title: "Stacje RMS", blocks: [
            .paragraph("Lista bramek pochodzi z Pat i jest zgodna z rodzajem aktywnego profilu (VARA HF albo VARA FM). Wczytuje się sama z pamięci Pat, bez internetu, po otwarciu zakładki i po zmianie pasma albo profilu; „Odśwież z winlink.org” pobiera aktualną listę przez internet. Gdy w Odebranych pojawi się od SERVICE lista kanałów zamówiona przez radio, Maclink zapamięta ją sam i można jej użyć, wybierając źródło „Winlink (radio)”. Przycisk „Zamów listę przez radio” zapisuje zamówienie w „Do wysłania”; lista przyjdzie przy kolejnym połączeniu."),
            .bullets([
                "Kolumna VFO (dial) to częstotliwość, na którą stroi się radio. W HF jest o 1,5 kHz niższa od środka sygnału, w FM jest równa częstotliwości bramki. Maclink stroi radio sam.",
                "Nad listą są wyszukiwarka znaku, filtr trybu i sortowanie (odległość, jakość ścieżki, znak, częstotliwość, pasmo, tryb); kliknięcie nagłówka kolumny też sortuje. Domyślnie lista jest posortowana według odległości od Twojego lokatora. Mapa obok pokazuje Twoją stację, bramki i ścieżkę do wybranej. Podwójne kliknięcie bramki od razu się z nią łączy, a wybrane sortowanie zostaje zapamiętane. Jakość ścieżki to prognoza propagacji z wbudowanego programu VOACAP dla bramek KF (dla UKF nie ma sensu); przy liście wszystkich pasm liczenie może potrwać kilkanaście sekund.",
                "„Ustaw jako domyślną” zapamiętuje stację dla przycisku „Połącz” na pasku narzędzi, osobno w każdym profilu.",
            ]),
            .heading("Dobór pasma (orientacyjnie)"),
            .bullets([
                "W dzień, 300–600 km: 40 m.",
                "Wieczorem i w nocy, do ok. 800 km: 80 m.",
                "Ponad 1000 km: 30 m, 20 m i wyżej, zależnie od pory i propagacji.",
            ]),
        ]),
        HelpTopic(id: "connect", icon: "bolt.horizontal", title: "Połączenie", blocks: [
            .paragraph("„Połącz” ustawia radio przez CAT, uruchamia modem, wywołuje bramkę i wymienia pocztę: wysyła wiadomości ze skrzynki „Do wysłania” i odbiera nowe. Po zakończeniu modem jest zatrzymywany, więc karta dźwiękowa wraca do innych programów."),
            .paragraph("W trakcie połączenia przycisk zmienia się w „Rozłącz”, które kończy połączenie w sposób uzgodniony z bramką."),
            .heading("Pasek stanu"),
            .bullets([
                "Znak bramki i czas połączenia.",
                "Prędkość modemu, np. „⇡ 88 bit/s · P4”: strzałka wskazuje nadawanie albo odbiór, P to poziom modulacji.",
                "Dane wysłane ↑ i odebrane ↓ w tym połączeniu.",
                "Bieżąca wiadomość i postęp w procentach.",
                "Lampki PTT, zajętości kanału i połączenia oraz S/N odbieranej stacji.",
            ]),
            .heading("Internet"),
            .paragraph("Przycisk „Telnet (internet)” wymienia pocztę z serwerem Winlink (CMS) przez internet, bez radia. Przydaje się do sprawdzenia konta i poczty."),
            .heading("Ulubione i historia"),
            .paragraph("Gwiazdka w zakładce Stacje RMS dodaje bramkę do Ulubionych; stamtąd połączysz się jednym kliknięciem, a Maclink sam przełączy profil radia. Historia połączeń zapisuje każdą sesję: datę, stację, łącze, wynik, liczbę wiadomości, przesłane dane i czas; „Połącz ponownie” powtarza wybraną sesję, a gwiazdka w pierwszej kolumnie dodaje stację do Ulubionych (albo ją z nich usuwa)."),
        ]),
        HelpTopic(id: "monitor", icon: "waveform", title: "Wodospad i wskaźniki", blocks: [
            .paragraph("Zakładka Modem pokazuje to, co słyszy modem: wodospad pasma audio od 0 do ok. 3 kHz, z zaznaczonym pasmem sygnału VARA, oraz mierniki. Działa w czasie połączenia i w trybie „Podgląd pasma”, który uruchamia sam modem, bez łączenia się z bramką."),
            .heading("Mierniki"),
            .bullets([
                "Odbiór: poziom dźwięku z radia w dBFS. Ustaw wzmocnienie wyjścia audio radia tak, by szum pasma był w zielonym zakresie, a silne sygnały nie dochodziły do czerwonego. Napis PRZESTER oznacza obcięte próbki.",
                "Nadawanie: poziom dźwięku wysyłanego do radia. Razem z ustawieniem wysterowania pozwala dobrać pełną moc bez ALC.",
                "S/N: stosunek sygnału do szumu odbieranej stacji. AFC: odchyłka częstotliwości, którą modem koryguje.",
                "Powtórzenia i bufor: ile ramek trzeba było powtórzyć i ile danych czeka na wysłanie.",
            ]),
            .heading("Wykres i lampki"),
            .paragraph("Wykres u góry pokazuje prędkość modemu w ostatnich trzech minutach. Lampki DATA, ACK, NACK, REQ, IDLE, BREAK i QRT zapalają się na chwilę po każdej ramce danego rodzaju: na zielono odebranej, na pomarańczowo nadanej. Wskaźniki VU, AFC i S/N pokazują poziom dźwięku, odchyłkę częstotliwości i stosunek sygnału do szumu. Kolory wodospadu (zielony albo kolorowy) wybiera się w panelu stanu."),
            .paragraph("Podgląd pasma przydaje się przed połączeniem: widać, czy kanał jest wolny i czy poziomy są ustawione dobrze. Na czas podglądu modem zajmuje kartę dźwiękową radia."),
            .paragraph("W podglądzie pasma przycisk „Ton próbny” włącza nadawanie z tonem z modemu (najwyżej 20 s). Sprawdzisz tak, czy dźwięk dochodzi do właściwego radia, jaka jest moc i czy nie ma ALC; suwakiem wysterowania zmienisz poziom na żywo, a wartość zapisze się w profilu. Pasek pod suwakiem pokazuje poziom nadawanego dźwięku, a wskaźnik ALC – odczyt ALC z radia (jeśli radio go podaje przez CAT). Jeśli radio nadaje samą nośną albo nie daje mocy, dźwięk idzie do innej karty albo radio bierze modulację z innego wejścia (w Icomach ustawienie DATA MOD = USB)."),
        ]),
        HelpTopic(id: "mail", icon: "envelope", title: "Poczta", blocks: [
            .bullets([
                "Odebrane: wiadomości pobrane z Winlink. Nieprzeczytane są pogrubione.",
                "Do wysłania: wiadomości czekające na najbliższe połączenie. Przyciskiem „Edytuj” poprawisz wiadomość przed wysłaniem.",
                "Wysłane i Archiwum: wiadomości już wysłane i odłożone.",
            ]),
            .paragraph("Adresatem może być znak (np. SP5ABC) albo adres e-mail; kilku adresatów rozdziela się przecinkami. Usunięta wiadomość trafia do Kosza systemowego."),
            .paragraph("Adresy, do których wysyłasz, zapisują się same w zakładce Kontakty; tam możesz nadać im nazwy, dodać nowe i usunąć zbędne. Podczas pisania w polach Do i DW pojawiają się podpowiedzi z kontaktów."),
            .paragraph("Nad listą wiadomości jest wyszukiwarka (temat, nadawca, adresaci i treść; wielkość liter i polskie znaki nie mają znaczenia) oraz sortowanie: od najnowszych, od najstarszych, po nadawcy albo po temacie. Własne foldery tworzysz przyciskiem „Nowy folder…” w pasku bocznym; wiadomości przenosisz do nich z menu podręcznego (prawy przycisk myszy) albo przyciskiem „Przenieś do”. Usunięcie folderu przenosi jego wiadomości do Archiwum. Kilka wiadomości zaznaczysz z klawiszem Shift (zakres) albo Cmd (pojedyncze), a potem usuniesz je, przeniesiesz albo zarchiwizujesz naraz; klawisz Delete usuwa zaznaczone. Wybrane sortowanie każdego folderu zostaje zapamiętane."),
            .paragraph("Przycisk „Raport pozycji” na pasku narzędzi wysyła Twoje położenie do systemu Winlink: współrzędne wpiszesz ręcznie, weźmiesz ze środka lokatora albo z usług lokalizacji Maca, a do tego krótki komentarz. Raport czeka w „Do wysłania” do najbliższego połączenia."),
            .note("Winlink przesyła tekst w zestawie zachodnioeuropejskim (ISO-8859-1). Polskie litery spoza niego (ą, ę, ł, ś, ż…) są przy wysyłce zamieniane na litery bez ogonków. Okno pisania o tym ostrzega."),
            .paragraph("Duże załączniki wydłużają połączenie radiowe: przy kilkudziesięciu bitach na sekundę kilobajt to kilka minut nadawania."),
        ]),
        HelpTopic(id: "modem", icon: "waveform", title: "Ustawienia modemu", blocks: [
            .bullets([
                "Pasmo modemu (HF): 500 Hz jest najodporniejsze, 2300 i 2750 Hz szybsze. Nie musi być równe pasmu bramki.",
                "Wysterowanie: suwak poziomu dźwięku z modemu (−40…0 dB) ze wskaźnikiem nadawania i ALC z radia. Ustaw tak, by radio dawało pełną moc, a ALC było nisko albo wcale.",
                "PTT lead / tail: wyprzedzenie włączenia nadawania przed dźwiękiem i opóźnienie wyłączenia po nim.",
                "Bufor nadawania: kolejka dźwięku nadawanego; zwiększ, gdy nadawanie się zacina.",
                "Kluczowanie: modem używa obecnego kluczowania VARA. Zmiana planowana na 2027 rok została wycofana w VARA HF 4.9.3 i FM 4.4.3, więc nic nie trzeba ustawiać.",
            ]),
            .paragraph("Puste pole „Program modemu” oznacza modem wbudowany w aplikację. Wpisana ścieżka ma pierwszeństwo."),
        ]),
        HelpTopic(id: "extras", icon: "point.3.connected.trianglepath.dotted", title: "P2P, czat i połączenia cykliczne", blocks: [
            .heading("Tylko radio (Hybrid)"),
            .paragraph("Przełącznik nad listą bramek zmienia sieć z „Winlink (CMS)” na „Tylko radio (Hybrid)”: poczta idzie przez sieć bramek Hybrid drogą radiową, bez internetu na bramce. Działa tylko z bramkami Hybrid i znakiem bez SSID. Pojedyncze połączenie w tym trybie wybierzesz z menu stacji."),
            .paragraph("Poczta do Ciebie wraca w tej sieci do Twoich stacji odbioru (MPS). Wybierz 2, najwyżej 3 bramki Hybrid przyciskiem „MPS i echo…” nad listą bramek albo w Ustawieniach → Konto Winlink. Zapis idzie przez internet i dociera do bramek w ciągu około doby, więc zrób to, zanim radio-only będzie potrzebne."),
            .paragraph("Test echo sprawdza całą drogę bez drugiej stacji: w tym samym oknie podaj znak bramki Hybrid i przygotuj test (wiadomość „/ping/”), połącz się radio-only, a po pewnym czasie połącz się radio-only ze swoją stacją MPS. Odpowiedź „Echo from…” trafi do Odebranych. Test nie wyjdzie w zwykłej sesji Winlink ani przez internet; pozostała poczta z „Do wysłania” wychodzi w każdej sesji, także radio-only."),
            .heading("P2P – stacja do stacji"),
            .paragraph("Zakładka P2P łączy się bezpośrednio z inną stacją (znak i częstotliwość VFO, bieżący profil). Wysyłane są tylko wiadomości zaadresowane wyłącznie do tej stacji. „Nasłuch” czeka na połączenia przychodzące. Przełącznik „Tylko P2P” w oknie pisania sprawia, że wiadomość nie trafi na serwer Winlink. Wiadomość musi mieć treść – Pat pomija puste."),
            .heading("Czat"),
            .paragraph("Zakładka Czat to rozmowa na klawiaturze przez VARA (XaraNext): „Włącz czat”, wpisz znak i „Wołaj” albo czekaj na wywołanie. Druga stacja potrzebuje tego samego modemu i częstotliwości; może to być Maclink albo tekstowy terminal VARA. Rozmowy są zapisywane osobno dla każdej stacji. Czat nie współpracuje z VarAC i nie działa z ARDOP."),
            .heading("Połączenia cykliczne"),
            .paragraph("Zakładka „Połączenia cykliczne” łączy się co wybrany czas (15 min – 24 h, liczone od północy) z zaznaczonymi ulubionymi stacjami, po kolei aż któraś odpowie. Można pomijać terminy, gdy nie ma poczty do wysłania. Termin w trakcie innej sesji, czatu albo nasłuchu P2P jest pomijany. To automatyczne nadawanie: zostaw sprawdzanie zajętości kanału włączone."),
        ]),
        HelpTopic(id: "updates", icon: "bell.badge", title: "Powiadomienia i aktualizacje", blocks: [
            .paragraph("Po sesji, która przyniosła nowe wiadomości, macOS pokazuje powiadomienie, a ikona w Docku liczbę nieprzeczytanych. Czat powiadamia o połączeniu i nowych wiadomościach, gdy Maclink jest w tle. Wyłączysz to w Ustawieniach → Powiadomienia."),
            .paragraph("Raz na dobę Maclink sprawdza na GitHubie, czy jest nowa wersja (wysyłany jest tylko numer wersji). Gdy jest, nad oknem pojawia się pasek z przyciskami „Co nowego”, „Pobierz” i „Pomiń tę wersję”, a macOS pokazuje powiadomienie. Ręcznie: menu Maclink → „Sprawdź uaktualnienia…”. Sprawdzanie wyłączysz w Ustawieniach → Powiadomienia."),
            .paragraph("Aktualizacja: pobierz nowy plik .dmg i przeciągnij Maclink do Aplikacji, zastępując starą wersję. Ustawienia, hasło i poczta zostają."),
        ]),
        HelpTopic(id: "diagnostics", icon: "stethoscope", title: "Log i diagnostyka", blocks: [
            .paragraph("Coś nie działa? Kliknij „Raport dla autora…” w zakładce Log albo w menu Pomoc, opisz problem, zapisz plik i kliknij „Wyślij…” (Mail, Wiadomości, AirDrop). Raport zawiera wersję programu, model Maca, znak, ustawienia aktywnego profilu, urządzenia audio i porty oraz log z tego i poprzedniego uruchomienia. Hasła i klucza API w nim nie ma, ale mogą być znaki stacji i tematy wiadomości. Maclink sam niczego nie wysyła."),
            .paragraph("Zakładka Log pokazuje na bieżąco komunikaty aplikacji, radia (CAT), modemu i Pat. „Zapisz do pliku…” zapisuje sam log jako plik tekstowy. Na dole zakładki Modem widać SWR odczytany z radia podczas nadawania (jeśli radio i serwer CAT go podają)."),
            .paragraph("Po włączeniu w Ustawieniach diagnostyki każda sesja radiowa zapisuje w folderze ~/Maclink-sesje:"),
            .bullets([
                "raport (.txt) z ustawieniami, podsumowaniem i pełnym dziennikiem,",
                "dziennik modemu (-modem.log) i dziennik Pat (-pat.log),",
                "nagranie odbioru, nadawania i PTT (.flac).",
            ]),
            .paragraph("Raport podaje m.in. ocenę Twojego sygnału przez bramkę i tempo dźwięku przy nadawaniu (norma 1,00–1,05); wyższe tempo oznacza gubienie próbek dźwięku."),
        ]),
        HelpTopic(id: "trouble", icon: "wrench.and.screwdriver", title: "Rozwiązywanie problemów", blocks: [
            .heading("Brak połączenia z serwerem CAT"),
            .paragraph("Sprawdź, czy program sterujący radiem działa, serwer CAT jest włączony, a adres i port w profilu się zgadzają. W FT-710 Control włącz też „Pozwól na PTT”."),
            .heading("Modem kończy pracę zaraz po starcie"),
            .paragraph("Zwykle chodzi o urządzenie audio (odłączone albo źle wybrane) albo brak zgody na mikrofon (Ustawienia systemowe → Prywatność i ochrona → Mikrofon)."),
            .heading("Modem nie słyszy radia (VU −120 dBFS)"),
            .paragraph("Modem dostaje ciszę, więc dźwięk z radia nie idzie na USB. Sprawdź w radiu, skąd bierze i dokąd wysyła dźwięk w trybie DATA: w FT-710 ustaw preset dla pracy cyfrowej (np. FT8) z dźwiękiem przez USB z tyłu radia; w Icomach DATA MOD = USB i poziom USB AF OUTPUT."),
            .heading("Dwa urządzenia audio o tej samej nazwie"),
            .paragraph("Gdy na liście jest kilka urządzeń o tej samej nazwie (np. dwa „USB Audio Device”), Maclink pokazuje przy nich producenta i zapamiętuje identyfikator urządzenia. Taki identyfikator zawiera gniazdo USB, więc po przełożeniu kabla do innego gniazda trzeba wybrać urządzenie ponownie."),
            .heading("Kilka portów szeregowych jednego radia"),
            .paragraph("Radia Icom z USB (np. IC-705, IC-7300, IC-9700) tworzą dwa porty: sterowanie CI-V jest zwykle na pierwszym (np. /dev/cu.usbserial-…20), a drugi służy do innych celów i na polecenia nie odpowiada. Jeśli zainstalowany jest sterownik Silicon Labs, ten sam port może być widoczny drugi raz jako /dev/cu.SLAB_USBtoUART; wybierz jedną nazwę i trzymaj się jej."),
            .heading("Kanał ciągle zajęty"),
            .paragraph("Jeśli Pat długo czeka na wolny kanał, a wodospad pokazuje tylko szum, modem bierze szum odbiornika za ruch na kanale. Wycisz szum w wyjściu audio radia (blokada szumów, w radiach Icom ustawienie USB AF SQL) albo zmniejsz poziom audio z radia."),
            .paragraph("Ten sam objaw daje filtr radia węższy niż pasmo modemu, np. 600 Hz przy 2300 Hz: modem widzi wtedy stały sygnał i nie zaczyna nadawać. W profilu wybierz filtr „według pasma modemu” albo poszerz filtr w radiu."),
            .heading("Bramka nie odpowiada"),
            .bullets([
                "Sprawdź propagację i wybierz pasmo odpowiednie do odległości i pory dnia.",
                "Sprawdź, czy radio nadaje i czy moc jest pełna, a ALC nie jest przesterowane.",
                "Spróbuj innej bramki; pojedyncza stacja może być zajęta albo wyłączona.",
            ]),
            .heading("Sesja nie kończy się po rozłączeniu"),
            .paragraph("Jeśli modem zgłosi koniec połączenia, a Pat nie zakończy pracy, Maclink zamyka sesję sam po kilkunastu sekundach."),
            .heading("Hamlib: rigctld nie startuje albo radio nie odpowiada"),
            .paragraph("Sprawdź, czy port szeregowy nie jest zajęty przez inny program sterujący radiem, czy model i prędkość zgadzają się z ustawieniami w menu radia, a w radiach Icom także adres CI-V. Komunikaty rigctld są w logu z oznaczeniem HAMLIB."),
            .heading("Porty 8310/8311 są zajęte"),
            .paragraph("Maclink pośredniczy między Pat a modemem na tych portach. Zamknij inne programy, które mogą ich używać, i spróbuj ponownie."),
        ]),
        HelpTopic(id: "about", icon: "info.circle", title: "Ograniczenia i licencje", blocks: [
            .bullets([
                "VARA HF 4.9.3 i VARA FM 4.4.3 (20 listopada 2026) wycofały zmianę kluczowania planowaną na 1 stycznia 2027 i pozostają zgodne ze starszymi wersjami, więc Maclink działa z bramkami także po tej dacie, w HF i w FM.",
                "Zgodność z VARA zależy od jej autora: przyszła wersja może ją znów zmienić, a wtedy potrzebna będzie aktualizacja modemu.",
                "Aplikacja działa na komputerach Mac z procesorem Apple.",
            ]),
            .paragraph("Pat (LA5NTA i współautorzy) i XaraNext (na bazie xara, Copyright (c) 2026 x0rro) są dostępne na licencji MIT, a Hamlib (rigctld) na licencjach LGPL i GPL; teksty licencji są w pakiecie aplikacji (Contents/Resources), a kod źródłowy Hamlib na github.com/Hamlib/Hamlib. VARA jest produktem EA5HVK; XaraNext to niezależny modem zgodny z VARA, niezwiązany z jej autorem."),
        ]),
        HelpTopic(id: "author", icon: "person.2", title: "Autor i podziękowania", blocks: [
            .paragraph("Autor aplikacji: Tomasz SP5XTF."),
            .paragraph("Podziękowania dla Tomasza SP5BOM za wsparcie, testy i pomysły w rozwoju aplikacji."),
        ]),
    ]

    // MARK: - English

    static let en: [HelpTopic] = [
        HelpTopic(id: "start", icon: "flag", title: "Getting started", blocks: [
            .paragraph("Maclink is a Winlink mail client for macOS. It exchanges messages by radio (VARA HF or VARA FM) or over the internet. Pat, the program that handles Winlink mail, and the XaraNext modem are built into the app, so nothing needs to be installed separately."),
            .heading("Before your first connection"),
            .bullets([
                "On first launch, enter your callsign, locator and Winlink password, or create a new account (see “Winlink account”).",
                "Set up radio control: start a program with a CAT server, e.g. FT-710 Control with CAT Share and “Allow PTT” enabled, or choose the built-in Hamlib in the profile.",
                "In Settings, choose a radio profile and set its audio input and output.",
                "In “RMS stations”, get the gateway list, pick a station and click “Connect”.",
            ]),
            .paragraph("On the first radio connection macOS asks for microphone access. Allow it: the modem receives audio from the radio through the audio input."),
        ]),
        HelpTopic(id: "account", icon: "person.crop.circle", title: "Winlink account", blocks: [
            .paragraph("The account is set up in Settings → Winlink account. The password is kept in the macOS keychain, not in a file."),
            .heading("I have an account"),
            .paragraph("Enter your callsign, locator (e.g. KO02md) and password. Maclink checks them with Winlink, which needs an internet connection. Without internet you can save the password without checking."),
            .heading("New account"),
            .paragraph("Choose “Create a new account”, enter a password (6–12 characters) and a password recovery e-mail, then accept the Winlink terms. If a standalone Pat is already set up on this Mac, its details can be loaded with one click."),
            .heading("Changing the password"),
            .bullets([
                "Change the password at winlink.org: log in and change it on the My Account tab (or in Winlink Express).",
                "In Maclink choose “Change password…” and enter the new password. Maclink checks and saves it.",
                "A new password may take a few minutes to start working. If the check fails, wait and try again.",
            ]),
            .paragraph("The password recovery e-mail can be read and changed in the same section. It should be an address outside Winlink."),
        ]),
        HelpTopic(id: "profiles", icon: "radio", title: "Radio profiles", blocks: [
            .paragraph("A profile holds the settings for one radio: CAT server, sound card, PTT method and type of link. Switch profiles with the picker in the toolbar; tuning, modem, gateway list and default station follow the profile."),
            .heading("CAT control"),
            .bullets([
                "External CAT server: Maclink connects to an existing Hamlib rigctld compatible server, e.g. CAT Share in FT-710 Control. Another program can use the radio at the same time.",
                "Hamlib (built-in): Maclink controls the radio itself through the serial port. Choose the model from the list (over 300 radios), the port, speed and PTT method. rigctld runs only during a connection, and the serial port must not be used by another program at that time.",
            ]),
            .heading("Type of link"),
            .bullets([
                "VARA HF: radio in DATA-U (PKTUSB) or USB, modem bandwidth 500, 2300 or 2750 Hz.",
                "VARA FM: radio in FM or DATA-FM, narrow or wide modem, gateways on 2 m, 70 cm, 6 m and 10 m.",
            ]),
            .heading("Modem"),
            .paragraph("A VARA HF profile can use the XaraNext modem (VARA compatible), Mercury, ION-HF or Data2G. Mercury, ION-HF and Data2G connect only to gateways running the same modem (service codes MERCURY, IONHF and DATA2G, e.g. YO4CIL-3, YO4CIL-6 and YO4CIL-5), and the gateway list then shows exactly those. The Maclink waterfall and meters work only with XaraNext; ION-HF shows its own waterfall in a small window. The connection status is shown in the status bar for all modems."),
            .heading("Radio mode"),
            .paragraph("For VARA HF choose DATA-U (PKTUSB) if the radio has a data mode; it is the best setting, because the radio then takes audio from the data input and cuts the microphone. Radios without a data mode, such as the IC-706MKIIG on HF, work in plain USB: then unplug or mute the microphone, turn off the speech processor and set a wide transmit filter. For VARA FM choose FM, or DATA-FM (PKTFM) if the radio has it."),
            .paragraph("Receive filter (HF): “by modem bandwidth” sets the radio's normal filter for a 500 Hz modem and 3000 Hz for wider ones. “Leave the filter alone” keeps the radio's filter; it must be wider than the modem bandwidth."),
            .heading("PTT"),
            .bullets([
                "Via CAT server: the modem sends the transmit command to the CAT server (Hamlib rigctld compatible), which keys the radio its own way, e.g. with a CAT command or the RTS line.",
                "VOX: the radio switches to transmit by itself when it hears audio from the modem.",
            ]),
            .heading("Examples"),
            .bullets([
                "Yaesu FT-710 with FT-710 Control: CAT server 127.0.0.1:4532, audio “USB Audio Device”, PTT via CAT server.",
                "Icom IC-706MKIIG with a CAT program: CAT server 127.0.0.1:4599, PTT via CAT server (the program keys the RTS line), audio from the sound card connected to the radio, USB mode on HF.",
                "Icom IC-9700 with built-in Hamlib: model 3081, port /dev/cu.usbserial-…20, 115200, PTT via CAT, DATA-FM mode, audio “USB Audio CODEC”. The modem may think the channel is busy; then the “Connect without waiting for a clear channel” option helps.",
            ]),
            .note("The CAT server should listen on this computer only (127.0.0.1). Access from the local network lets anyone on it key your transmitter."),
        ]),
        HelpTopic(id: "stations", icon: "antenna.radiowaves.left.and.right", title: "RMS stations", blocks: [
            .paragraph("The gateway list comes from Pat and matches the active profile type (VARA HF or VARA FM). It loads by itself from Pat's stored copy, without internet, when you open the tab and when you change band or profile; “Refresh from winlink.org” downloads the current list over the internet. When a channel list requested by radio arrives in the Inbox from SERVICE, Maclink stores it and you can use it by choosing the “Winlink (radio)” source. The “Request list by radio” button puts a request in the Outbox; the list arrives with the next connection."),
            .bullets([
                "The VFO (dial) column is the frequency the radio is tuned to. On HF it is 1.5 kHz below the signal center; on FM it equals the gateway frequency. Maclink tunes the radio for you.",
                "Above the list there is a callsign search, a mode filter and sorting (distance, path quality, callsign, frequency, band, mode); clicking a column header sorts too. By default the list is sorted by distance from your locator. The map shows your station, the gateways and the path to the selected one. Double-clicking a gateway connects to it straight away, and the chosen sorting is remembered. Path quality is a propagation prediction from the built-in VOACAP program for HF gateways (it does not apply to VHF/UHF); for all bands the calculation may take a dozen or so seconds.",
                "“Set as default” remembers the station for the toolbar “Connect” button, separately for each profile.",
            ]),
            .heading("Choosing a band (rough guide)"),
            .bullets([
                "Daytime, 300–600 km: 40 m.",
                "Evening and night, up to about 800 km: 80 m.",
                "Over 1000 km: 30 m, 20 m and up, depending on time and propagation.",
            ]),
        ]),
        HelpTopic(id: "connect", icon: "bolt.horizontal", title: "Connecting", blocks: [
            .paragraph("“Connect” tunes the radio via CAT, starts the modem, calls the gateway and exchanges mail: it sends messages from the Outbox and receives new ones. Afterwards the modem is stopped, so the sound card is free for other programs."),
            .paragraph("During a connection the button turns into “Disconnect”, which ends the link in agreement with the gateway."),
            .heading("Status bar"),
            .bullets([
                "Gateway callsign and connection time.",
                "Modem speed, e.g. “⇡ 88 bit/s · P4”: the arrow shows transmit or receive, P is the modulation level.",
                "Data sent ↑ and received ↓ in this connection.",
                "The current message and its progress in percent.",
                "PTT, channel busy and connected lamps, and the S/N of the received station.",
            ]),
            .heading("Internet"),
            .paragraph("The “Telnet (internet)” button exchanges mail with the Winlink server (CMS) over the internet, without the radio. It is useful for checking your account and mail."),
            .heading("Favourites and history"),
            .paragraph("The star on the RMS stations tab adds a gateway to Favourites; connect from there with one click and Maclink switches the radio profile for you. Connection history records every session: date, station, link, result, message counts, data and duration; “Connect again” repeats the selected session, and the star in the first column adds the station to Favourites (or removes it)."),
        ]),
        HelpTopic(id: "monitor", icon: "waveform", title: "Waterfall and meters", blocks: [
            .paragraph("The Modem tab shows what the modem hears: a waterfall of the audio band from 0 to about 3 kHz, with the VARA signal passband marked, and meters. It works during a connection and in “Band preview”, which starts the modem alone without connecting to a gateway."),
            .heading("Meters"),
            .bullets([
                "Receive: audio level from the radio in dBFS. Set the radio's audio output so band noise is in the green range and strong signals do not reach red. CLIPPING means samples were cut off.",
                "Transmit: audio level sent to the radio. Together with the drive level it lets you reach full power without ALC.",
                "S/N: signal-to-noise ratio of the received station. AFC: the frequency offset the modem is correcting.",
                "Retries and buffer: how many frames had to be repeated and how much data is waiting to be sent.",
            ]),
            .heading("Chart and lamps"),
            .paragraph("The chart at the top shows the modem speed over the last three minutes. The DATA, ACK, NACK, REQ, IDLE, BREAK and QRT lamps light briefly after each frame of that kind: green when received, orange when sent. The VU, AFC and S/N gauges show the audio level, frequency offset and signal-to-noise ratio. Waterfall colours (green or colour) are chosen in the state panel."),
            .paragraph("Band preview is useful before connecting: you can see whether the channel is free and whether levels are right. During the preview the modem uses the radio's sound card."),
            .paragraph("During band preview the “Test tone” button makes the radio transmit a tone from the modem (up to 20 s). Use it to check that audio reaches the right radio, the power and that there is no ALC; the drive slider changes the level live and saves it in the profile. The bar under the slider shows the transmitted audio level and the ALC meter shows ALC read from the radio (if the radio reports it over CAT). If the radio sends a bare carrier or no power, audio goes to another sound card or the radio takes modulation from another input (on Icom radios set DATA MOD = USB)."),
        ]),
        HelpTopic(id: "mail", icon: "envelope", title: "Mail", blocks: [
            .bullets([
                "Inbox: messages received from Winlink. Unread ones are shown in bold.",
                "Outbox: messages waiting for the next connection. Use “Edit” to change a message before it is sent.",
                "Sent and Archive: messages already sent and filed away.",
            ]),
            .paragraph("A recipient can be a callsign (e.g. SP5ABC) or an e-mail address; separate several with commas. A deleted message goes to the system Trash."),
            .paragraph("Addresses you send to are saved automatically on the Contacts tab, where you can name them, add new ones and remove old ones. While writing, the To and Cc fields suggest addresses from your contacts."),
            .paragraph("Above the message list there is a search field (subject, sender, recipients and text; case and accents do not matter) and sorting: newest, oldest, by sender or by subject. Create your own folders with “New folder…” in the sidebar and move messages there from the context menu (right-click) or the “Move to” button. Deleting a folder moves its messages to the Archive. Select several messages with Shift (a range) or Cmd (individual ones) and delete, move or archive them at once; the Delete key deletes the selection. The sorting you choose for each folder is remembered."),
            .paragraph("The “Position report” toolbar button sends your position to the Winlink system: enter coordinates by hand, take the centre of your locator or use the Mac's Location Services, and add a short comment. The report waits in the Outbox until the next connection."),
            .note("Winlink carries text in the Western European character set (ISO-8859-1). Letters outside it, such as Polish ą, ę, ł, are replaced with plain letters when sending. The compose window warns about this."),
            .paragraph("Large attachments make the radio connection longer: at a few dozen bits per second, one kilobyte takes several minutes to send."),
        ]),
        HelpTopic(id: "modem", icon: "waveform", title: "Modem settings", blocks: [
            .bullets([
                "Modem bandwidth (HF): 500 Hz is the most robust, 2300 and 2750 Hz are faster. It does not have to match the gateway's bandwidth.",
                "Drive level: slider for the modem audio level (−40…0 dB) with a transmit meter and ALC from the radio. Set it so the radio gives full power with ALC low or none.",
                "PTT lead / tail: how long transmit starts before the audio and stays on after it.",
                "TX buffer: the queue of transmitted audio; increase it if transmission stutters.",
                "Keying: the modem uses the current VARA keying. The change planned for 2027 was withdrawn in VARA HF 4.9.3 and FM 4.4.3, so nothing needs to be set.",
            ]),
            .paragraph("An empty “Modem program” field means the modem built into the app. A path entered there takes precedence."),
        ]),
        HelpTopic(id: "extras", icon: "point.3.connected.trianglepath.dotted", title: "P2P, chat and scheduled connections", blocks: [
            .heading("Radio-only (Hybrid)"),
            .paragraph("The switch above the gateway list changes the network from “Winlink (CMS)” to “Radio-only (Hybrid)”: mail goes through the Hybrid gateway network over the radio, without internet at the gateway. Works only with Hybrid gateways and a callsign without SSID. For a single connection use the station menu."),
            .paragraph("In this network mail for you returns to your message pickup stations (MPS). Choose 2, at most 3 Hybrid gateways with the “MPS and echo…” button above the gateway list or in Settings → Winlink account. Saving goes over the internet and reaches the gateways within about a day, so do it before you need radio-only."),
            .paragraph("The echo test checks the whole path without a second station: in the same window enter a Hybrid gateway callsign and prepare the test (a “/ping/” message), connect radio-only, and some time later connect radio-only to your own MPS. The “Echo from…” reply lands in the Inbox. The test is never sent in an ordinary Winlink session or over the internet; other mail in the Outbox goes out in any session, radio-only included."),
            .heading("P2P – station to station"),
            .paragraph("The P2P tab connects directly to another station (callsign and VFO frequency, current profile). Only messages addressed solely to that station are sent. “Listen” waits for incoming connections. The “P2P only” switch in the compose window keeps a message away from the Winlink server. A message needs a body – Pat skips empty ones."),
            .heading("Chat"),
            .paragraph("The Chat tab is a keyboard conversation over VARA (XaraNext): “Turn chat on”, type a callsign and “Call”, or wait to be called. The other station needs the same modem and frequency; it can be Maclink or a plain-text VARA terminal. Conversations are kept per station. Chat is not compatible with VarAC and does not work with ARDOP."),
            .heading("Scheduled connections"),
            .paragraph("The “Scheduled connections” tab connects at a chosen interval (15 min – 24 h, counted from midnight) to the checked favourite stations, in order until one answers. Times can be skipped when there is no mail to send. A time that falls during another session, chat or P2P listening is skipped. This is automatic transmission: keep the busy-channel check on."),
        ]),
        HelpTopic(id: "updates", icon: "bell.badge", title: "Notifications and updates", blocks: [
            .paragraph("After a session that brought new mail, macOS shows a notification and the Dock icon shows the unread count. Chat notifies about a connection and new messages while Maclink is in the background. Turn this off in Settings → Notifications."),
            .paragraph("Once a day Maclink checks GitHub for a new version (only the version number is sent). When there is one, a bar above the window offers “What's new”, “Download” and “Skip this version”, and macOS shows a notification. Manually: Maclink menu → “Check for Updates…”. Turn checking off in Settings → Notifications."),
            .paragraph("To update, download the new .dmg and drag Maclink to Applications, replacing the old version. Settings, password and mail stay."),
        ]),
        HelpTopic(id: "diagnostics", icon: "stethoscope", title: "Log and diagnostics", blocks: [
            .paragraph("Something does not work? Click “Report for the Author…” on the Log tab or in the Help menu, describe the problem, save the file and click “Send…” (Mail, Messages, AirDrop). The report contains the program version, the Mac model, your callsign, the active profile settings, audio devices and ports, and the log of this and the previous run. Your password and API key are not in it, but station callsigns and message subjects may be. Maclink sends nothing by itself."),
            .paragraph("The Log tab shows live messages from the app, the radio (CAT), the modem and Pat. “Save to file…” saves just the log as a text file. The bottom of the Modem tab shows the SWR read from the radio while transmitting (if the radio and CAT server report it)."),
            .paragraph("With diagnostics enabled in Settings, every radio session saves to the ~/Maclink-sesje folder:"),
            .bullets([
                "a report (.txt) with settings, a summary and the full log,",
                "the modem log (-modem.log) and the Pat log (-pat.log),",
                "a recording of receive, transmit and PTT (.flac).",
            ]),
            .paragraph("The report includes the gateway's rating of your signal and the audio rate while transmitting (normal 1.00–1.05); a higher rate means audio samples are being lost."),
        ]),
        HelpTopic(id: "trouble", icon: "wrench.and.screwdriver", title: "Troubleshooting", blocks: [
            .heading("No connection to the CAT server"),
            .paragraph("Check that the radio control program is running, its CAT server is enabled, and the address and port in the profile match. In FT-710 Control also enable “Allow PTT”."),
            .heading("The modem quits right after starting"),
            .paragraph("Usually the audio device is disconnected or wrongly chosen, or microphone access is missing (System Settings → Privacy & Security → Microphone)."),
            .heading("The modem does not hear the radio (VU −120 dBFS)"),
            .paragraph("The modem receives silence, so the radio's audio does not go to USB. Check in the radio where audio comes from and goes to in DATA mode: on the FT-710 set a digital-mode preset (e.g. FT8) with audio over the rear USB; on Icom radios DATA MOD = USB and the USB AF OUTPUT level."),
            .heading("Two audio devices with the same name"),
            .paragraph("When several devices share a name (e.g. two “USB Audio Device”), Maclink shows their manufacturer and remembers the device identifier. The identifier includes the USB socket, so after moving the cable to another socket choose the device again."),
            .heading("Several serial ports for one radio"),
            .paragraph("Icom radios with USB (e.g. IC-705, IC-7300, IC-9700) create two ports: CI-V control is usually on the first (e.g. /dev/cu.usbserial-…20), the second serves other purposes and does not answer commands. With the Silicon Labs driver installed the same port may also appear as /dev/cu.SLAB_USBtoUART; pick one name and stick to it."),
            .heading("Channel always busy"),
            .paragraph("If Pat keeps waiting for a clear channel while the waterfall shows only noise, the modem takes receiver noise for traffic. Mute the noise on the radio audio output (squelch; on Icom radios the USB AF SQL setting) or lower the radio audio level."),
            .paragraph("A radio filter narrower than the modem bandwidth, e.g. 600 Hz with 2300 Hz, looks the same: the modem sees a constant signal and never starts transmitting. Choose the “by modem bandwidth” filter in the profile or widen the filter on the radio."),
            .heading("The gateway does not answer"),
            .bullets([
                "Check propagation and choose a band that suits the distance and time of day.",
                "Check that the radio transmits at full power without overdriving ALC.",
                "Try another gateway; a single station may be busy or off the air.",
            ]),
            .heading("The session does not end after disconnecting"),
            .paragraph("If the modem reports the end of the link but Pat does not quit, Maclink ends the session itself after a dozen or so seconds."),
            .heading("Hamlib: rigctld does not start or the radio does not respond"),
            .paragraph("Check that no other radio control program is using the serial port, and that the model and speed match the radio's menu settings, plus the CI-V address on Icom radios. rigctld messages appear in the Log marked HAMLIB."),
            .heading("Ports 8310/8311 are in use"),
            .paragraph("Maclink relays traffic between Pat and the modem on these ports. Close other programs that might use them and try again."),
        ]),
        HelpTopic(id: "about", icon: "info.circle", title: "Limitations and licenses", blocks: [
            .bullets([
                "VARA HF 4.9.3 and VARA FM 4.4.3 (20 November 2026) withdrew the keying change planned for 1 January 2027 and stay compatible with older versions, so Maclink keeps working with gateways after that date, on HF and FM.",
                "Compatibility with VARA depends on its author: a future version may change it again, and the modem would then need an update.",
                "The app runs on Macs with Apple silicon.",
            ]),
            .paragraph("Pat (LA5NTA and contributors) and XaraNext (based on xara, Copyright (c) 2026 x0rro) are available under the MIT license, and Hamlib (rigctld) under the LGPL and GPL; the license texts are inside the app bundle (Contents/Resources), and the Hamlib source code is at github.com/Hamlib/Hamlib. VARA is a product of EA5HVK; XaraNext is an independent VARA-compatible modem not affiliated with its author."),
        ]),
        HelpTopic(id: "author", icon: "person.2", title: "Author and thanks", blocks: [
            .paragraph("Author of the app: Tomasz SP5XTF."),
            .paragraph("Thanks to Tomasz SP5BOM for support, testing and ideas in developing the app."),
        ]),
    ]
}
