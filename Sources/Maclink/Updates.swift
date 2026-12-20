import AppKit
import Foundation
import SwiftUI
import UserNotifications

/// Numer wersji „1.10.10” porównywany liczbowo (v na początku pomijane).
/// Wersje z dopiskiem (np. „1.11.0-beta1”) nie są traktowane jako wydania.
struct AppVersion: Comparable, CustomStringConvertible {
    let parts: [Int]

    init?(_ text: String) {
        var s = text.trimmingCharacters(in: .whitespaces)
        if s.hasPrefix("v") || s.hasPrefix("V") { s.removeFirst() }
        let parts = s.split(separator: ".", omittingEmptySubsequences: false).map { Int($0) }
        guard !parts.isEmpty, parts.count <= 4, parts.allSatisfy({ ($0 ?? -1) >= 0 }) else { return nil }
        self.parts = parts.compactMap { $0 }
    }

    static func < (a: AppVersion, b: AppVersion) -> Bool {
        let n = max(a.parts.count, b.parts.count)
        for i in 0..<n {
            let x = i < a.parts.count ? a.parts[i] : 0
            let y = i < b.parts.count ? b.parts[i] : 0
            if x != y { return x < y }
        }
        return false
    }

    static func == (a: AppVersion, b: AppVersion) -> Bool { !(a < b) && !(b < a) }

    var description: String { parts.map(String.init).joined(separator: ".") }
}

/// Opublikowane wydanie z GitHub Releases.
struct ReleaseInfo: Equatable, Identifiable {
    var version: String
    var tag: String
    var pageURL: URL
    var dmgURL: URL?
    var notes: String
    var published: Date?

    var id: String { tag }
}

enum UpdateCheck {
    /// Repozytorium „właściciel/nazwa” wpisane przy budowaniu (Info.plist: MaclinkGitHubRepository).
    static var repository: String? {
        guard let repo = Bundle.main.object(forInfoDictionaryKey: "MaclinkGitHubRepository") as? String,
              isValidRepository(repo) else { return nil }
        return repo
    }

    static func isValidRepository(_ repo: String) -> Bool {
        let parts = repo.split(separator: "/", omittingEmptySubsequences: false)
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_."))
        return parts.count == 2 && parts.allSatisfy {
            !$0.isEmpty && $0 != "." && $0 != ".." && String($0).unicodeScalars.allSatisfy(allowed.contains)
        }
    }

    static var currentVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
    }

    /// Odczyt odpowiedzi https://api.github.com/repos/<repo>/releases/latest.
    /// Szkice i wydania testowe GitHub tu nie zwraca; dla pewności i tak są odrzucane.
    static func parseLatest(_ data: Data) throws -> ReleaseInfo {
        struct Asset: Decodable {
            let name: String
            let browser_download_url: URL
        }
        struct Release: Decodable {
            let tag_name: String
            let html_url: URL
            let body: String?
            let draft: Bool?
            let prerelease: Bool?
            let published_at: Date?
            let assets: [Asset]?
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let r = try decoder.decode(Release.self, from: data)
        guard r.draft != true, r.prerelease != true, let version = AppVersion(r.tag_name) else {
            throw UpdateError.noRelease
        }
        let dmg = r.assets?.first { $0.name.hasPrefix("Maclink") && $0.name.hasSuffix(".dmg") }
        return ReleaseInfo(version: version.description, tag: r.tag_name, pageURL: r.html_url,
                           dmgURL: dmg?.browser_download_url, notes: r.body ?? "", published: r.published_at)
    }

    static func fetchLatest(repository: String) async throws -> ReleaseInfo {
        guard let url = URL(string: "https://api.github.com/repos/\(repository)/releases/latest") else {
            throw UpdateError.noRelease
        }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("Maclink/\(currentVersion)", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: request)
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        if code == 404 { throw UpdateError.noRelease }
        guard code == 200 else { throw UpdateError.http(code) }
        return try parseLatest(data)
    }

    /// Czy wydanie jest nowsze od działającej wersji.
    static func isNewer(_ release: ReleaseInfo, than current: String) -> Bool {
        guard let new = AppVersion(release.version), let now = AppVersion(current) else { return false }
        return now < new
    }

    /// Sprawdzanie automatyczne: co najwyżej raz na dobę.
    static let interval: TimeInterval = 24 * 3600

    static func isDue(lastCheck: Date?, now: Date = Date()) -> Bool {
        guard let lastCheck else { return true }
        return now.timeIntervalSince(lastCheck) >= interval || now < lastCheck
    }
}

enum UpdateError: LocalizedError {
    case noRelease
    case http(Int)

    var errorDescription: String? {
        switch self {
        case .noRelease: return L("Na GitHubie nie ma jeszcze opublikowanego wydania")
        case .http(let code): return L("GitHub odpowiedział kodem %ld", code)
        }
    }
}

extension AppModel {
    private enum UpdateKeys {
        static let lastCheck = "Maclink.updateLastCheck"
        static let skipped = "Maclink.updateSkippedVersion"
        static let notified = "Maclink.updateNotifiedVersion"
    }

    /// Start aplikacji: sprawdzenie (jeśli włączone i minęła doba), potem co kilka godzin.
    func startUpdateChecks() {
        updateTask?.cancel()
        guard settings.checkForUpdates, UpdateCheck.repository != nil else { return }
        updateTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                let last = UserDefaults.standard.object(forKey: UpdateKeys.lastCheck) as? Date
                if UpdateCheck.isDue(lastCheck: last) {
                    await self.checkForUpdates(userInitiated: false)
                }
                try? await Task.sleep(nanoseconds: 6 * 3600 * 1_000_000_000)
            }
        }
    }

    /// Sprawdza najnowsze wydanie na GitHubie. Z menu pokazuje wynik zawsze,
    /// automatycznie – tylko gdy jest nowa wersja, której użytkownik nie pominął.
    func checkForUpdates(userInitiated: Bool) async {
        guard let repo = UpdateCheck.repository else {
            if userInitiated {
                updateMessage = L("Ta kopia Maclinka nie ma wpisanego repozytorium GitHub, więc nie może sprawdzać aktualizacji (zbudowana lokalnie bez GITHUB_REPO).")
            }
            return
        }
        if userInitiated { updateMessage = L("Sprawdzam…") }
        do {
            let release = try await UpdateCheck.fetchLatest(repository: repo)
            UserDefaults.standard.set(Date(), forKey: UpdateKeys.lastCheck)
            let current = UpdateCheck.currentVersion
            guard UpdateCheck.isNewer(release, than: current) else {
                availableUpdate = nil
                if userInitiated {
                    updateMessage = L("Masz najnowszą wersję (%@).", current)
                }
                return
            }
            let skipped = UserDefaults.standard.string(forKey: UpdateKeys.skipped)
            if userInitiated || skipped != release.version {
                availableUpdate = release
                if userInitiated { updateMessage = nil }
                addLog("APP", L("dostępna nowa wersja Maclink %@ (masz %@)", release.version, current))
                notifyUpdate(release)
            }
        } catch {
            if userInitiated {
                updateMessage = L("Nie udało się sprawdzić aktualizacji: %@", error.localizedDescription)
            } else {
                addLog("APP", L("sprawdzanie aktualizacji: %@", error.localizedDescription))
            }
        }
    }

    func skipUpdate(_ release: ReleaseInfo) {
        UserDefaults.standard.set(release.version, forKey: UpdateKeys.skipped)
        availableUpdate = nil
    }

    func downloadUpdate(_ release: ReleaseInfo) {
        NSWorkspace.shared.open(release.dmgURL ?? release.pageURL)
    }

    /// Powiadomienie macOS – raz na wersję.
    private func notifyUpdate(_ release: ReleaseInfo) {
        guard UserDefaults.standard.string(forKey: UpdateKeys.notified) != release.version else { return }
        UserDefaults.standard.set(release.version, forKey: UpdateKeys.notified)
        let content = UNMutableNotificationContent()
        content.title = L("Dostępna nowa wersja Maclink %@", release.version)
        content.body = L("Masz wersję %@. Kliknij, aby otworzyć stronę wydania.", UpdateCheck.currentVersion)
        content.userInfo = ["url": release.pageURL.absoluteString]
        let request = UNNotificationRequest(identifier: "maclink-update-" + release.version, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }
}

/// Pasek nad zawartością okna, gdy jest nowa wersja.
struct UpdateBanner: View {
    @EnvironmentObject var model: AppModel
    let release: ReleaseInfo
    @State private var showNotes = false

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "arrow.down.app.fill")
                .foregroundColor(.accentColor)
                .font(.title3)
            VStack(alignment: .leading, spacing: 1) {
                Text(L("Dostępna nowa wersja Maclink %@", release.version))
                    .font(.callout.bold())
                Text(L("Masz wersję %@.", UpdateCheck.currentVersion))
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            Spacer()
            Button(L("Co nowego")) { showNotes = true }
            Button(L("Pobierz")) { model.downloadUpdate(release) }
                .buttonStyle(.borderedProminent)
            Button(L("Pomiń tę wersję")) { model.skipUpdate(release) }
            Button {
                model.availableUpdate = nil
            } label: {
                Image(systemName: "xmark")
            }
            .buttonStyle(.borderless)
            .help(L("Przypomnij później"))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Color.accentColor.opacity(0.12))
        .sheet(isPresented: $showNotes) {
            ReleaseNotesView(release: release)
        }
    }
}

struct ReleaseNotesView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var model: AppModel
    let release: ReleaseInfo

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L("Maclink %@ – co nowego", release.version))
                .font(.title2.bold())
            ScrollView {
                Text(attributedNotes)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            HStack {
                Button(L("Strona wydania")) { NSWorkspace.shared.open(release.pageURL) }
                Spacer()
                Button(L("Zamknij")) { dismiss() }
                Button(L("Pobierz")) {
                    model.downloadUpdate(release)
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 560, height: 460)
    }

    private var attributedNotes: AttributedString {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        return (try? AttributedString(markdown: release.notes, options: options)) ?? AttributedString(release.notes)
    }
}

/// Polecenie w menu Maclink.
struct CheckForUpdatesButton: View {
    @ObservedObject var model: AppModel

    var body: some View {
        Button(L("Sprawdź uaktualnienia…")) {
            Task { await model.checkForUpdates(userInitiated: true) }
        }
    }
}
