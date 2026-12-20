import SwiftUI
import AppKit

private let winlinkURL = URL(string: "https://winlink.org")!
private let winlinkTermsURL = URL(string: "https://winlink.org/terms_conditions")!

// MARK: - Konfiguracja konta (pierwsze uruchomienie i zmiana konta)

struct AccountSetupView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss

    enum Mode: Hashable {
        case existing
        case create
    }

    @State private var mode: Mode = .existing
    @State private var callsign = ""
    @State private var locator = ""
    @State private var password = ""
    @State private var passwordRepeat = ""
    @State private var recoveryEmail = ""
    @State private var consent = false
    @State private var working = false
    @State private var message: String?
    @State private var messageIsError = false
    @State private var offerSaveAnyway = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L("Konto Winlink"))
                .font(.title2.bold())
            Text(L("Hasło jest przechowywane w pęku kluczy macOS. Sprawdzenie konta wymaga połączenia z internetem."))
                .font(.callout)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if let imported = PatConfig.standaloneAccount(), mode == .existing {
                HStack {
                    Image(systemName: "square.and.arrow.down")
                    Text(L("Znaleziono konfigurację Pat dla %@.", imported.callsign))
                    Button(L("Wczytaj")) {
                        callsign = imported.callsign
                        locator = imported.locator
                        password = imported.password
                        passwordRepeat = imported.password
                    }
                }
                .font(.callout)
            }

            Picker("", selection: $mode) {
                Text(L("Mam konto")).tag(Mode.existing)
                Text(L("Załóż nowe konto")).tag(Mode.create)
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            Form {
                TextField(L("Znak"), text: $callsign, prompt: Text(L("np. SP5XTF")))
                TextField(L("Lokator"), text: $locator, prompt: Text(L("np. KO02md")))
                SecureField(L("Hasło"), text: $password)
                if mode == .create {
                    SecureField(L("Powtórz hasło"), text: $passwordRepeat)
                    TextField(L("E-mail do odzyskiwania hasła"), text: $recoveryEmail, prompt: Text(L("zalecany, spoza Winlink")))
                }
            }

            if mode == .create {
                VStack(alignment: .leading, spacing: 6) {
                    Text(L("Znak, hasło i adres e-mail zostaną wysłane do systemu Winlink, który założy konto. Dane podlegają warunkom i polityce prywatności Winlink."))
                        .font(.caption)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack {
                        Toggle(L("Zgadzam się"), isOn: $consent)
                        Link(L("Warunki Winlink"), destination: winlinkTermsURL)
                            .font(.caption)
                    }
                }
            }

            if let message {
                Text(message)
                    .font(.callout)
                    .foregroundColor(messageIsError ? .red : .green)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack {
                if working {
                    ProgressView().controlSize(.small)
                }
                Spacer()
                Button(L("Później")) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                if offerSaveAnyway {
                    Button(L("Zapisz bez sprawdzenia")) { save() }
                }
                Button(mode == .existing ? L("Sprawdź i zapisz") : L("Załóż konto")) { submit() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(working || !inputValid)
            }
        }
        .padding(20)
        .frame(width: 520)
        .onAppear {
            callsign = model.settings.callsign
            locator = model.settings.locator
        }
        .onChange(of: mode) { _ in
            message = nil
            offerSaveAnyway = false
        }
    }

    private var inputValid: Bool {
        guard AccountRules.isValidCallsign(callsign), AccountRules.isValidLocator(locator), !password.isEmpty else {
            return false
        }
        if mode == .create {
            return AccountRules.isValidNewPassword(password) && password == passwordRepeat && consent
        }
        return true
    }

    private func show(_ text: String, error: Bool) {
        message = text
        messageIsError = error
    }

    @MainActor
    private func save() {
        working = true
        Task { @MainActor in
            await model.saveAccount(callsign: callsign, locator: locator, password: password)
            working = false
            dismiss()
        }
    }

    @MainActor
    private func submit() {
        let call = callsign.uppercased()
        working = true
        message = nil
        offerSaveAnyway = false
        Task { @MainActor in
            defer { working = false }
            switch mode {
            case .existing:
                switch await model.checkPassword(callsign: call, locator: locator, password: password) {
                case .valid:
                    await model.saveAccount(callsign: call, locator: locator, password: password)
                    dismiss()
                case .invalid(let reason):
                    show(L("Nie udało się potwierdzić hasła: %@", reason), error: true)
                    // Bez internetu nie da się sprawdzić hasła, a zapisać je można.
                    offerSaveAnyway = true
                }
            case .create:
                if let exists = await model.accountExists(callsign: call, locator: locator), exists {
                    show(L("Konto %@ już istnieje. Wybierz „Mam konto” i podaj jego hasło.", call), error: true)
                    return
                }
                if let failure = await model.createAccount(callsign: call, locator: locator, password: password, recoveryEmail: recoveryEmail) {
                    show(L("Nie udało się założyć konta: %@", failure), error: true)
                    return
                }
                await model.saveAccount(callsign: call, locator: locator, password: password)
                show(L("Konto %@ zostało założone.", call), error: false)
                dismiss()
            }
        }
    }
}

// MARK: - Zmiana hasła

struct ChangePasswordView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var password = ""
    @State private var passwordRepeat = ""
    @State private var working = false
    @State private var errorText: String?
    @State private var offerSaveAnyway = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L("Zmiana hasła Winlink"))
                .font(.title2.bold())

            VStack(alignment: .leading, spacing: 6) {
                Text(L("1. Zmień hasło na stronie winlink.org: zaloguj się znakiem i obecnym hasłem, a potem zmień je w zakładce My Account."))
                Text(L("2. Wpisz tu nowe hasło. Maclink sprawdzi je w systemie Winlink i zapisze w pęku kluczy."))
                Text(L("Nowe hasło może zacząć działać dopiero po kilku minutach. Jeśli sprawdzenie się nie powiedzie, odczekaj chwilę i spróbuj ponownie."))
                    .foregroundColor(.secondary)
            }
            .font(.callout)
            .fixedSize(horizontal: false, vertical: true)

            Link(L("Otwórz winlink.org"), destination: winlinkURL)

            Form {
                SecureField(L("Nowe hasło"), text: $password)
                SecureField(L("Powtórz hasło"), text: $passwordRepeat)
            }

            if let errorText {
                Text(errorText)
                    .font(.callout)
                    .foregroundColor(.red)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack {
                if working {
                    ProgressView().controlSize(.small)
                }
                Spacer()
                Button(L("Anuluj")) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                if offerSaveAnyway {
                    Button(L("Zapisz bez sprawdzenia")) {
                        model.savePassword(password)
                        dismiss()
                    }
                }
                Button(L("Sprawdź i zapisz")) { submit() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(working || password.isEmpty || password != passwordRepeat)
            }
        }
        .padding(20)
        .frame(width: 520)
    }

    @MainActor
    private func submit() {
        working = true
        errorText = nil
        offerSaveAnyway = false
        Task { @MainActor in
            defer { working = false }
            let result = await model.checkPassword(callsign: model.settings.callsign, locator: model.settings.locator, password: password)
            switch result {
            case .valid:
                model.savePassword(password)
                dismiss()
            case .invalid(let reason):
                errorText = L("Winlink nie przyjął tego hasła: %@", reason)
                offerSaveAnyway = true
            }
        }
    }
}

// MARK: - Sekcja konta w Ustawieniach

struct AccountSettings: View {
    @EnvironmentObject var model: AppModel
    @State private var emailDraft = ""
    @State private var emailMessage: String?
    @State private var working = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            FieldRow(L("Znak")) {
                Text(model.settings.callsign.isEmpty ? L("nieskonfigurowany") : model.settings.callsign)
                    .font(.system(.body, design: .monospaced))
            }
            FieldRow(L("Lokator")) {
                Text(model.settings.locator.isEmpty ? "—" : model.settings.locator)
                    .font(.system(.body, design: .monospaced))
            }
            FieldRow(L("Hasło")) {
                Text(model.accountReady ? L("zapisane w pęku kluczy") : L("brak"))
                    .foregroundColor(model.accountReady ? .secondary : .orange)
            }
            HStack {
                Button(model.accountReady ? L("Zmień konto…") : L("Skonfiguruj konto…")) {
                    model.showAccountSetup = true
                }
                Button(L("Zmień hasło…")) {
                    model.showPasswordChange = true
                }
                .disabled(!model.accountReady)
            }

            if model.accountReady {
                Divider()
                FieldRow(L("E-mail do odzyskiwania")) {
                    TextField(model.recoveryEmail ?? L("nieodczytany"), text: $emailDraft)
                        .textFieldStyle(.roundedBorder)
                    Button(L("Odczytaj")) {
                        working = true
                        Task { @MainActor in
                            await model.loadRecoveryEmail()
                            working = false
                        }
                    }
                    .disabled(working)
                    Button(L("Zapisz")) {
                        let email = emailDraft.trimmingCharacters(in: .whitespaces)
                        working = true
                        Task { @MainActor in
                            if let failure = await model.setRecoveryEmail(email) {
                                emailMessage = failure
                            } else {
                                emailMessage = L("Zapisano.")
                                emailDraft = ""
                            }
                            working = false
                        }
                    }
                    .disabled(working || !emailDraft.contains("@"))
                }
                Text(L("Adres, na który Winlink wyśle hasło, gdy je zapomnisz. Powinien być spoza Winlink."))
                    .font(.caption)
                    .foregroundColor(.secondary)
                if let emailMessage {
                    Text(emailMessage)
                        .font(.caption)
                        .textSelection(.enabled)
                }
            }
        }
    }
}
