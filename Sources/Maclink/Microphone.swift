import AVFoundation
import AppKit

/// Zgoda macOS na mikrofon (wejście audio z radia).
///
/// Modemy są osobnymi programami uruchamianymi przez Maclink. Gdy o mikrofon pierwszy
/// pyta modem, a nie sama aplikacja, macOS potrafi nie pokazać okna zgody i po kilku
/// sekundach odmówić (XaraNext: „AudioQueueStart: CoreAudio error -66681”). Dlatego
/// Maclink pyta sam, zanim uruchomi modem.
enum Microphone {
    static var status: AVAuthorizationStatus {
        AVCaptureDevice.authorizationStatus(for: .audio)
    }

    /// Prosi o zgodę, jeśli jeszcze nie było pytania. Zwraca, czy dostęp jest.
    static func ensureAccess() async -> Bool {
        switch status {
        case .authorized:
            return true
        case .notDetermined:
            return await withCheckedContinuation { continuation in
                AVCaptureDevice.requestAccess(for: .audio) { granted in
                    continuation.resume(returning: granted)
                }
            }
        default:
            return false
        }
    }

    static func openPrivacySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone") {
            NSWorkspace.shared.open(url)
        }
    }

    /// Czy wiersz z dziennika modemu wskazuje na brak dostępu do wejścia audio.
    static func looksLikeAccessProblem(_ line: String) -> Bool {
        line.contains("-66681") || line.contains("AudioQueueStart")
    }
}

/// XaraNext (z łatką Maclinka) przechwytuje dźwięk przez AudioQueue, a gdy to nie startuje,
/// przechodzi na AUHAL. Maclink zapamiętuje takie wejścia, żeby następnym razem od razu
/// użyć AUHAL i nie czekać kilkunastu sekund na błąd.
enum XaraCapture {
    static let environmentKey = "XARA_COREAUDIO_CAPTURE"
    /// Odbiór i nadawanie przez AUHAL (jak ARDOP/miniaudio); nadawanie tylko przy karcie 48 kHz.
    static let halEnvironment = [environmentKey: "hal", "XARA_COREAUDIO_PLAYBACK": "hal"]
    private static let key = "Maclink.xaraHALCaptureDevices"

    static func usesHAL(device: String) -> Bool {
        (UserDefaults.standard.stringArray(forKey: key) ?? []).contains(device)
    }

    static func rememberHAL(device: String) {
        var list = UserDefaults.standard.stringArray(forKey: key) ?? []
        guard !list.contains(device) else { return }
        list.append(device)
        UserDefaults.standard.set(list, forKey: key)
    }
}

extension AppModel {
    /// Sprawdza zgodę na mikrofon przed startem modemu; przy odmowie wyjaśnia w logu, co zrobić.
    func ensureMicrophoneAccess() async -> Bool {
        let before = Microphone.status
        if await Microphone.ensureAccess() {
            if before == .notDetermined {
                addLog("APP", L("macOS: zgoda na mikrofon udzielona"))
            }
            return true
        }
        sessionStatus = L("Brak zgody macOS na mikrofon")
        addLog("APP", L("BŁĄD: macOS nie pozwala Maclinkowi na dostęp do mikrofonu, więc modem nie usłyszy radia. Włącz Maclink w Ustawieniach systemowych → Prywatność i ochrona → Mikrofon (otwieram to okno). Jeśli Maclinka nie ma na liście albo przełącznik nie pomaga: zamknij Maclink, w Terminalu wpisz „tccutil reset Microphone pl.sp5xtf.maclink” i uruchom Maclink ponownie – zapyta o zgodę."))
        Microphone.openPrivacySettings()
        return false
    }

    /// Podpowiedź po błędzie wejścia audio XaraNext (zwykle brak zgody na mikrofon).
    func noteModemAudioError(_ line: String) {
        guard Microphone.looksLikeAccessProblem(line), !audioHintShown else { return }
        audioHintShown = true
        let state: String
        switch Microphone.status {
        case .authorized: state = L("zgoda udzielona")
        case .denied: state = L("odmowa")
        case .restricted: state = L("zablokowana")
        default: state = L("jeszcze nie pytano")
        }
        addLog("APP", L("Modem nie może otworzyć wejścia audio (zgoda na mikrofon według macOS: %@). Najczęściej to zgoda na mikrofon: Ustawienia systemowe → Prywatność i ochrona → Mikrofon → Maclink. Gdy zgoda jest, a błąd wraca: zamknij Maclink, w Terminalu „tccutil reset Microphone pl.sp5xtf.maclink”, uruchom ponownie i zezwól; pomaga też „sudo killall coreaudiod”.", state))
    }
}
