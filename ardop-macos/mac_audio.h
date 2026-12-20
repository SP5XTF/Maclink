// Maclink: dźwięk dla ardopcf na macOS (miniaudio → CoreAudio).
// Osobny plik, żeby nagłówek miniaudio nie spotkał się z makrami ardopcf (BOOL, VOID, min, max…).
// Licencja MIT, jak ardopcf.
#ifndef MAC_AUDIO_H
#define MAC_AUDIO_H

#include <stddef.h>

// Lista urządzeń do logu: wywołuje callback dla każdego urządzenia (indeks, nazwa).
typedef void (*mac_audio_list_cb)(int index, const char *name, int is_default);
int mac_audio_list(int capture, mac_audio_list_cb cb);

// Otwiera urządzenie: nazwa (fragment nazwy, bez rozróżniania wielkości liter), numer z listy
// albo pusta/„ARDOP”/„default” = domyślne. Próbki 16-bit, podana częstotliwość i liczba kanałów
// (miniaudio przelicza z formatu karty). Zwraca 0 przy powodzeniu, w msg opis błędu.
int mac_audio_open_capture(const char *device, int rate, int channels, char *msg, size_t msglen);
int mac_audio_open_playback(const char *device, int rate, int channels, char *msg, size_t msglen);
void mac_audio_close_capture(void);
void mac_audio_close_playback(void);

// Wejście: ile ramek czeka, odczyt dokładnie n ramek (0, gdy mniej), wyczyszczenie bufora.
size_t mac_audio_capture_available(void);
size_t mac_audio_capture_read(short *frames, size_t n);
void mac_audio_capture_discard(void);

// Wyjście: ile ramek zmieści się w buforze, zapis, ile czeka jeszcze na odtworzenie.
size_t mac_audio_playback_space(void);
size_t mac_audio_playback_write(const short *frames, size_t n);
size_t mac_audio_playback_pending(void);
int mac_audio_playback_channels(void);
int mac_audio_capture_channels(void);

#endif
