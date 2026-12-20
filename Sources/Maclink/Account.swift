import Foundation
import Security

// MARK: - Pęk kluczy

/// Hasło Winlink przechowywane w pęku kluczy macOS (osobno dla każdego znaku).
enum Keychain {
    static let service = "pl.sp5xtf.maclink.winlink"

    private static func query(_ account: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account.uppercased(),
        ]
    }

    static func password(for callsign: String) -> String? {
        guard !callsign.isEmpty else { return nil }
        var q = query(callsign)
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    @discardableResult
    static func setPassword(_ password: String, for callsign: String) -> Bool {
        guard !callsign.isEmpty else { return false }
        let data = Data(password.utf8)
        let status = SecItemUpdate(query(callsign) as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        if status == errSecSuccess { return true }
        guard status == errSecItemNotFound else { return false }
        var add = query(callsign)
        add[kSecValueData as String] = data
        add[kSecAttrLabel as String] = L("Maclink – hasło Winlink %@", callsign.uppercased())
        return SecItemAdd(add as CFDictionary, nil) == errSecSuccess
    }

    static func deletePassword(for callsign: String) {
        SecItemDelete(query(callsign) as CFDictionary)
    }
}

// MARK: - Konfiguracja Pat należąca do Maclink

/// Maclink trzyma własny plik konfiguracji Pat (nie rusza konfiguracji samodzielnego Pat).
/// Hasło nie trafia do pliku: Pat dostaje je w zmiennej środowiska PAT_SECURELOGINPASSWORD.
enum PatConfig {
    static var directory: String {
        NSHomeDirectory() + "/Library/Application Support/Maclink"
    }

    static var path: String {
        directory + "/pat-config.json"
    }

    /// Konfiguracja samodzielnego Pat na macOS (do jednorazowego importu).
    static var standalonePath: String {
        NSHomeDirectory() + "/Library/Application Support/pat/config.json"
    }

    static let passwordVariable = "PAT_SECURELOGINPASSWORD"

    static func environment(password: String?) -> [String: String] {
        guard let password, !password.isEmpty else { return [:] }
        return [passwordVariable: password]
    }

    /// Nakłada ustawienia Maclink na słownik konfiguracji Pat, zachowując pozostałe pola.
    static func apply(to dictionary: [String: Any], callsign: String, locator: String, bandwidth: Int,
                      voacap: (executable: String, dataDir: String)? = nil,
                      serviceCodes: [String] = ["PUBLIC"],
                      ardop: (bandwidth: Int, ptt: Bool, cat: String)? = nil) -> [String: Any] {
        var config = dictionary
        config["mycall"] = callsign.uppercased()
        config["locator"] = locator
        // Hasło trzyma pęk kluczy, nie plik.
        config["secure_login_password"] = ""
        // Pat łączy się z przekaźnikiem Maclink, który liczy przesłane bajty (zob. ModemPorts).
        // Radio stroi Maclink, a PTT kluczuje modem; to samo dla VARA HF i VARA FM.
        for section in ["varahf", "varafm"] {
            var vara = config[section] as? [String: Any] ?? [:]
            vara["addr"] = "localhost:\(ModemPorts.patCommand)"
            if section == "varahf" {
                vara["bandwidth"] = bandwidth
            }
            vara["rig"] = ""
            vara["ptt_ctrl"] = false
            config[section] = vara
        }
        // ARDOP: Pat łączy się z ardopcf bezpośrednio i sam kluczuje PTT przez serwer CAT
        // (rigctld) Maclink, zapisany jako radio „maclink”.
        var rigs = config["hamlib_rigs"] as? [String: Any] ?? [:]
        var ardopSection = config["ardop"] as? [String: Any] ?? [:]
        ardopSection["addr"] = "localhost:\(ArdopCommand.hostPort)"
        if let ardop {
            ardopSection["arq_bandwidth"] = ["Forced": false, "Max": ardop.bandwidth]
            ardopSection["ptt_ctrl"] = ardop.ptt
            ardopSection["rig"] = ardop.ptt ? "maclink" : ""
            ardopSection["cwid_enabled"] = true
            if ardop.ptt {
                rigs["maclink"] = ["address": ardop.cat, "network": "tcp"]
            } else {
                rigs.removeValue(forKey: "maclink")
            }
        } else {
            // Bez ARDOP Pat nie łączy się z radiem (inaczej próbowałby przy każdym uruchomieniu).
            ardopSection["rig"] = ""
            ardopSection["ptt_ctrl"] = false
            rigs.removeValue(forKey: "maclink")
        }
        config["ardop"] = ardopSection
        config["hamlib_rigs"] = rigs
        // Kody usługi decydują, jakie bramki pokazuje lista: PUBLIC (VARA) albo np. MERCURY.
        config["service_codes"] = serviceCodes
        // Prognoza propagacji (jakość ścieżki na liście bramek) z VOACAP wbudowanego w Maclink.
        if let voacap {
            config["prediction"] = [
                "engine": "voacap",
                "voacap": ["executable": voacap.executable, "data_dir": voacap.dataDir],
            ]
        }
        return config
    }

    static func read(_ path: String) -> [String: Any]? {
        guard let data = FileManager.default.contents(atPath: path),
              let object = try? JSONSerialization.jsonObject(with: data),
              let dictionary = object as? [String: Any] else {
            return nil
        }
        return dictionary
    }

    static func write(_ dictionary: [String: Any], to path: String) throws {
        let data = try JSONSerialization.data(withJSONObject: dictionary, options: [.prettyPrinted, .sortedKeys])
        try FileManager.default.createDirectory(atPath: (path as NSString).deletingLastPathComponent, withIntermediateDirectories: true)
        try data.write(to: URL(fileURLWithPath: path), options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: path)
    }

    /// Dane konta z konfiguracji samodzielnego Pat.
    static func standaloneAccount() -> (callsign: String, locator: String, password: String)? {
        guard let config = read(standalonePath),
              let callsign = config["mycall"] as? String, !callsign.isEmpty else {
            return nil
        }
        return (
            callsign.uppercased(),
            config["locator"] as? String ?? "",
            config["secure_login_password"] as? String ?? ""
        )
    }
}

// MARK: - Sprawdzanie danych

enum AccountRules {
    /// Znak: litery i cyfry, opcjonalnie SSID (np. SP5XTF-10).
    static func isValidCallsign(_ text: String) -> Bool {
        let value = text.uppercased()
        guard value.count >= 3, value.count <= 12 else { return false }
        let allowed = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-")
        guard value.unicodeScalars.allSatisfy({ allowed.contains($0) }) else { return false }
        return value.contains { $0.isNumber } && value.first != "-" && value.last != "-"
    }

    /// Lokator QTH: 4 albo 6 znaków (np. KO02, KO02md).
    static func isValidLocator(_ text: String) -> Bool {
        let c = Array(text.uppercased())
        guard c.count == 4 || c.count == 6 else { return false }
        guard ("A"..."R").contains(c[0]), ("A"..."R").contains(c[1]),
              c[2].isNumber, c[3].isNumber else {
            return false
        }
        if c.count == 6 {
            return ("A"..."X").contains(c[4]) && ("A"..."X").contains(c[5])
        }
        return true
    }

    /// Wymaganie Pat przy zakładaniu konta.
    static func isValidNewPassword(_ text: String) -> Bool {
        (6...12).contains(text.count)
    }
}
