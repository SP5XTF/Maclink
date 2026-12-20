# Poczta

Sekcja **Poczta** w pasku bocznym zawiera foldery:

| Folder | Zawartość |
|---|---|
| **Odebrane** | wiadomości pobrane z Winlink; nieprzeczytane są pogrubione, ich liczba jest w pasku bocznym i na ikonie w Docku |
| **Do wysłania** | wiadomości czekające na najbliższe połączenie; **Edytuj** poprawia wiadomość przed wysłaniem |
| **Wysłane** | wiadomości już oddane bramce albo stacji |
| **Archiwum** | wiadomości odłożone |
| własne foldery | **Nowy folder…** w pasku bocznym; zmiana nazwy i usuwanie prawym przyciskiem (wiadomości z usuniętego folderu trafiają do Archiwum) |

## Pisanie

**Nowa wiadomość** na pasku narzędzi. Adresatem jest znak (`SP5ABC`) albo
adres e-mail; kilku rozdziela się przecinkami. Pola Do i DW podpowiadają adresy
z **Kontaktów**. Załączniki dodaje przycisk ze spinaczem.

- Wiadomość musi mieć treść: Winlink odrzuca puste wiadomości, a Pat po cichu
  je pomija. Maclink nie pozwoli wysłać pustej wiadomości, a taką w „Do
  wysłania” oznacza pomarańczowym ostrzeżeniem.
- Winlink przesyła tekst w ISO-8859-1. Litery spoza tego zestawu (ą, ę, ł, ś,
  ż…) są zamieniane na litery bez ogonków; okno pisania o tym ostrzega.
- Duże załączniki wydłużają sesję radiową: przy kilkudziesięciu bitach na
  sekundę kilobajt to kilka minut.
- **Tylko P2P** sprawia, że wiadomość nie trafi na serwer Winlink: pójdzie
  tylko w bezpośredniej sesji [P2P](P2P-i-radio-only) z adresatem.

## Wyszukiwanie i porządkowanie

Nad listą: wyszukiwarka (temat, nadawca, adresaci i treść; wielkość liter
i polskie znaki nie mają znaczenia) i sortowanie (od najnowszych, od
najstarszych, po nadawcy, po temacie — zapamiętywane dla każdego folderu).
Kilka wiadomości zaznaczysz z Shift (zakres) albo Cmd (pojedyncze) i usuniesz,
przeniesiesz albo zarchiwizujesz naraz; klawisz **Delete** usuwa zaznaczone.
**Przenieś do** albo menu pod prawym przyciskiem przenosi wiadomości między
folderami. Usunięte wiadomości trafiają do Kosza macOS.

## Kontakty

Adresy, do których piszesz, same zapisują się w **Kontaktach**. Tam nadasz im
nazwy, dodasz nowe albo usuniesz zbędne.

## Raport pozycji

**Raport pozycji** (pasek narzędzi) wkłada do „Do wysłania” Twoje położenie —
wpisane ręcznie, ze środka lokatora albo z usług lokalizacji macOS — z krótkim
komentarzem. Wychodzi przy najbliższym połączeniu i pojawia się na mapach
pozycji Winlink.

## Gdzie jest poczta

Maclink korzysta ze skrzynki Pat (`~/Library/Application Support/pat/mailbox/<ZNAK>`),
więc samodzielny Pat na tym samym Macu widzi te same wiadomości. Powiadomienia
o nowej poczcie: zobacz [Powiadomienia i aktualizacje](Powiadomienia-i-aktualizacje).
