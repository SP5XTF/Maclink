import SwiftUI
import AppKit
import UniformTypeIdentifiers

/// Dane komputera do raportu.
enum MacInfo {
    /// Oznaczenie modelu, np. „Mac16,12”.
    static var model: String {
        var size = 0
        guard sysctlbyname("hw.model", nil, &size, nil, 0) == 0, size > 0 else { return "?" }
        var bytes = [CChar](repeating: 0, count: size)
        guard sysctlbyname("hw.model", &bytes, &size, nil, 0) == 0 else { return "?" }
        return String(cString: bytes)
    }
}

/// Okno „Raport dla autora”: opis problemu, zapis pliku i wysłanie go pocztą, przez Wiadomości lub AirDrop.
struct TesterReportView: View {
    @EnvironmentObject var model: AppModel
    @State private var note = ""
    @State private var saved: URL?
    @State private var failure: String?

    var body: some View {
        // Odczyt ustawienia języka sprawia, że okno odświeża się po jego zmianie.
        let _ = model.settings.language
        VStack(alignment: .leading, spacing: 12) {
            Text(L("Raport dla autora"))
                .font(.title2.bold())
            Text(L("Co się stało? Napisz, co robisz, czego oczekujesz i co widzisz (możesz też podać godzinę)."))
                .fixedSize(horizontal: false, vertical: true)
            TextEditor(text: $note)
                .font(.body)
                .frame(minHeight: 110)
                .overlay(RoundedRectangle(cornerRadius: 5).stroke(Color.secondary.opacity(0.4)))
            Text(L("Plik zawiera opis, wersję programu, model Maca, znak, ustawienia aktywnego profilu, listę urządzeń audio i portów oraz log z tego i poprzedniego uruchomienia. W logu mogą być znaki stacji i tematy wiadomości. Hasła i klucza API w nim nie ma. Program sam niczego nie wysyła."))
                .font(.caption)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Button(L("Zapisz raport…")) { save() }
                    .keyboardShortcut(.defaultAction)
                if let saved {
                    ShareLink(item: saved, subject: Text(L("Raport Maclink"))) {
                        Label(L("Wyślij…"), systemImage: "square.and.arrow.up")
                    }
                    Button(L("Pokaż w Finderze")) {
                        NSWorkspace.shared.activateFileViewerSelecting([saved])
                    }
                }
                Spacer()
            }
            if let saved {
                Text(L("Zapisano: %@. Teraz kliknij „Wyślij…” i wybierz Mail, Wiadomości albo AirDrop.", saved.lastPathComponent))
                    .font(.caption)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let failure {
                Text(failure)
                    .font(.caption)
                    .foregroundColor(.red)
            }
        }
        .padding(20)
        .frame(minWidth: 520, minHeight: 380)
    }

    @MainActor
    private func save() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = TesterReport.fileName(callsign: model.settings.callsign, date: Date())
        panel.allowedContentTypes = [.plainText]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try model.testerReport(note: note).write(to: url, atomically: true, encoding: .utf8)
            saved = url
            failure = nil
        } catch {
            saved = nil
            failure = L("BŁĄD zapisu raportu: %@", error.localizedDescription)
        }
    }
}

/// Otwiera okno raportu (menu Pomoc i zakładka Log).
struct TesterReportButton: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button(L("Raport dla autora…")) { openWindow(id: "report") }
    }
}
