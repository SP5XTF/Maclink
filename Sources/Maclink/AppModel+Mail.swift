import Foundation

// Poczta: skrzynki, pisanie, odpowiedzi.
extension AppModel {
    // MARK: - Poczta

    func messages(in folder: MailFolder) -> [MailMessage] {
        folders[folder] ?? []
    }

    var unreadCount: Int {
        messages(in: .inbox).filter { $0.unread }.count
    }

    var store: MailboxStore? {
        patEnvironment.map { MailboxStore(userPath: $0.userPath) }
    }

    /// Pyta Pat o położenie skrzynki (`pat env`) i wczytuje wszystkie foldery.
    func reloadMailbox() async {
        guard let patPath = settings.resolvedPatPath() else {
            mailboxError = L("Nie znaleziono programu pat. Wpisz jego ścieżkę w Ustawieniach.")
            return
        }
        guard !settings.callsign.isEmpty else {
            mailboxError = L("Skonfiguruj konto Winlink (Ustawienia → Konto Winlink).")
            return
        }
        if let environment = patEnvironment, environment.mycall.uppercased() != settings.callsign.uppercased() {
            // Zmieniono konto: skrzynka innego znaku.
            patEnvironment = nil
        }
        if patEnvironment == nil {
            do {
                try await ensurePatConfig()
                let result = try await runCapture(path: patPath, arguments: patArgs(["env"]))
                guard let environment = PatEnvironment.parse(result.output) else {
                    mailboxError = L("Pat nie podał położenia skrzynki (polecenie „pat env”). Sprawdź konfigurację: pat configure.")
                    addLog("PAT", "pat env: " + String(result.output.prefix(400)))
                    return
                }
                patEnvironment = environment
                addLog("PAT", L("znak %@, skrzynka %@, wersja %@", environment.mycall, environment.userPath, environment.version))
            } catch {
                mailboxError = L("Nie udało się uruchomić pat: %@", error.localizedDescription)
                return
            }
        }
        guard let store else { return }
        // Testy echo odłożone na czas sesji, której nie dokończono (np. zamknięcie aplikacji).
        if !patRunning { store.releaseEchoTests() }
        let loaded = await Task.detached { (store.loadAll(), store.customFolders()) }.value
        folders = loaded.0
        customFolders = loaded.1
        seedAddressBookIfNeeded()
        importChannelListIfNeeded()
        mailboxError = nil
        noteMailboxReloaded()
    }

    func markRead(_ id: String, in folder: MailFolder) {
        guard let store, var list = folders[folder],
              let index = list.firstIndex(where: { $0.id == id }), list[index].unread else {
            return
        }
        store.markRead(path: list[index].path)
        list[index].unread = false
        folders[folder] = list
        updateDockBadge()
    }

    func archive(_ message: MailMessage) {
        guard let store else { return }
        do {
            try store.move(path: message.path, to: .archive)
            addLog("APP", L("wiadomość %@ przeniesiona do Archiwum", message.id))
        } catch {
            addLog("APP", L("BŁĄD archiwizacji: %@", error.localizedDescription))
        }
        Task { await reloadMailbox() }
    }

    /// Przenosi wiadomość do innego folderu (Pat albo własnego).
    func move(_ message: MailMessage, to folder: MailFolder) {
        guard let store, folder != message.folder else { return }
        do {
            try store.move(path: message.path, to: folder)
            addLog("APP", L("wiadomość %@ przeniesiona do folderu %@", message.id, folder.title))
        } catch {
            addLog("APP", L("BŁĄD przenoszenia: %@", error.localizedDescription))
        }
        Task { await reloadMailbox() }
    }

    // MARK: - Foldery własne

    @discardableResult
    func createFolder(named name: String) -> MailFolder? {
        guard let store, MailFolder.isValidName(name) else { return nil }
        guard !customFolders.contains(where: { $0.customName?.lowercased() == name.trimmingCharacters(in: .whitespaces).lowercased() }) else {
            return nil
        }
        do {
            let folder = try store.createFolder(name)
            Task { await reloadMailbox() }
            return folder
        } catch {
            addLog("APP", L("BŁĄD tworzenia folderu: %@", error.localizedDescription))
            return nil
        }
    }

    func renameFolder(_ folder: MailFolder, to name: String) {
        guard let store, folder.isCustom, MailFolder.isValidName(name) else { return }
        do {
            _ = try store.renameFolder(folder, to: name)
        } catch {
            addLog("APP", L("BŁĄD zmiany nazwy folderu: %@", error.localizedDescription))
        }
        Task { await reloadMailbox() }
    }

    /// Usuwa folder własny; jego wiadomości trafiają do Archiwum.
    func deleteFolder(_ folder: MailFolder) {
        guard let store, folder.isCustom else { return }
        do {
            try store.deleteFolder(folder)
            addLog("APP", L("folder %@ usunięty, wiadomości przeniesione do Archiwum", folder.title))
        } catch {
            addLog("APP", L("BŁĄD usuwania folderu: %@", error.localizedDescription))
        }
        Task { await reloadMailbox() }
    }

    /// Foldery, do których można przenieść wiadomość z danego folderu.
    func moveTargets(from folder: MailFolder) -> [MailFolder] {
        ([.inbox, .archive] + customFolders).filter { $0 != folder }
    }

    // MARK: - Wiele wiadomości naraz

    /// Usuwa zaznaczone wiadomości (do Kosza) jednym odświeżeniem skrzynki.
    func delete(_ messages: [MailMessage]) {
        guard let store, !messages.isEmpty else { return }
        var done = 0
        for message in messages {
            do {
                try store.trash(path: message.path)
                done += 1
            } catch {
                addLog("APP", L("BŁĄD usuwania: %@", error.localizedDescription))
            }
        }
        addLog("APP", L("wiadomości przeniesione do Kosza: %ld", done))
        Task { await reloadMailbox() }
    }

    /// Przenosi zaznaczone wiadomości do folderu (np. Archiwum albo folderu własnego).
    func move(_ messages: [MailMessage], to folder: MailFolder) {
        guard let store, !messages.isEmpty else { return }
        var done = 0
        for message in messages where message.folder != folder {
            do {
                try store.move(path: message.path, to: folder)
                done += 1
            } catch {
                addLog("APP", L("BŁĄD przenoszenia: %@", error.localizedDescription))
            }
        }
        addLog("APP", L("wiadomości przeniesione do folderu %@: %ld", folder.title, done))
        Task { await reloadMailbox() }
    }

    // MARK: - Zapamiętane sortowanie

    /// Sortowanie wybrane dla folderu, pamiętane między zakładkami i uruchomieniami.
    func mailSort(for folder: MailFolder) -> MessageSort {
        let saved = UserDefaults.standard.dictionary(forKey: "Maclink.mailSort") as? [String: String]
        return saved?[folder.rawValue].flatMap(MessageSort.init(rawValue:)) ?? .newest
    }

    func setMailSort(_ sort: MessageSort, for folder: MailFolder) {
        var saved = UserDefaults.standard.dictionary(forKey: "Maclink.mailSort") as? [String: String] ?? [:]
        saved[folder.rawValue] = sort.rawValue
        UserDefaults.standard.set(saved, forKey: "Maclink.mailSort")
        objectWillChange.send()
    }

    func delete(_ message: MailMessage) {
        guard let store else { return }
        do {
            try store.trash(path: message.path)
            addLog("APP", L("wiadomość %@ przeniesiona do Kosza", message.id))
        } catch {
            addLog("APP", L("BŁĄD usuwania: %@", error.localizedDescription))
        }
        Task { await reloadMailbox() }
    }

    /// Otwiera wiadomość z „Do wysłania” do edycji. Załączniki są zapisywane do plików
    /// tymczasowych, żeby trafiły do nowej wersji wiadomości.
    func edit(_ message: MailMessage) {
        guard message.folder == .outbox else { return }
        let dir = NSTemporaryDirectory() + "maclink-edit-" + message.id
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        var paths = [String]()
        for attachment in message.attachments {
            let path = dir + "/" + attachment.name
            if FileManager.default.createFile(atPath: path, contents: attachment.data) {
                paths.append(path)
            }
        }
        draft = Draft(
            to: message.to.joined(separator: ", "),
            cc: message.cc.joined(separator: ", "),
            subject: message.subject,
            body: message.body,
            attachmentPaths: paths,
            p2pOnly: message.p2pOnly,
            replacing: message
        )
    }

    /// Po zapisaniu nowej wersji usuwa starą wiadomość z „Do wysłania”.
    func finishEditing(_ original: MailMessage) {
        do {
            try FileManager.default.removeItem(atPath: original.path)
            addLog("APP", L("wiadomość %@ zastąpiona nową wersją", original.id))
        } catch {
            // Stara wersja zostaje; lepiej mieć dwie niż żadnej.
            addLog("APP", L("BŁĄD usuwania starej wersji wiadomości: %@", error.localizedDescription))
        }
        try? FileManager.default.removeItem(atPath: NSTemporaryDirectory() + "maclink-edit-" + original.id)
        Task { await reloadMailbox() }
    }

    func newMessage() {
        draft = Draft()
    }

    func reply(to message: MailMessage) {
        var subject = message.subject.trimmingCharacters(in: .whitespaces)
        if !subject.lowercased().hasPrefix("re:") {
            subject = "Re: " + subject
        }
        let quoted = message.body
            .split(separator: "\n", omittingEmptySubsequences: false)
            .map { "> " + String($0) }
            .joined(separator: "\n")
        let header = "\n\n--- \(message.from), \(message.dateText) ---\n"
        draft = Draft(to: message.from, cc: "", subject: subject, body: header + quoted + "\n")
    }

    nonisolated static func splitAddresses(_ text: String) -> [String] {
        text.split(whereSeparator: { $0 == "," || $0 == ";" || $0 == " " || $0 == "\n" })
            .map { String($0).trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    /// Zapisuje wiadomość w skrzynce „Do wysłania” poleceniem `pat compose`.
    /// Zwraca nil przy powodzeniu albo opis błędu.
    func post(to: String, cc: String, subject: String, body: String, attachmentPaths: [String], p2pOnly: Bool = false, rememberRecipients: Bool = true) async -> String? {
        guard let patPath = settings.resolvedPatPath() else {
            return L("Nie znaleziono programu pat.")
        }
        let recipients = AppModel.splitAddresses(to)
        let copies = AppModel.splitAddresses(cc)
        guard !recipients.isEmpty else { return L("Podaj co najmniej jednego adresata.") }
        let cleanSubject = Latin1.sanitize(subject.trimmingCharacters(in: .whitespaces))
        guard !cleanSubject.isEmpty else { return L("Podaj temat wiadomości.") }
        // Pat zapisuje wiadomość bez treści, ale potem jej nie wysyła („Empty body”),
        // także gdy ma załączniki. Lepiej powiedzieć to od razu.
        guard !body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return L("Wpisz treść wiadomości. Winlink nie przyjmuje wiadomości bez treści (także z samym załącznikiem), a Pat takiej nie wyśle.")
        }

        var args = ["compose", "-s", cleanSubject]
        if p2pOnly {
            args.append("--p2p-only")
        }
        for address in copies {
            args += ["-c", address]
        }
        for path in attachmentPaths {
            args += ["-a", path]
        }
        args += recipients

        let cleanBody = Latin1.sanitize(body)
        let input = cleanBody.data(using: .isoLatin1, allowLossyConversion: true) ?? Data(cleanBody.utf8)
        do {
            try await ensurePatConfig()
            let result = try await runCapture(path: patPath, arguments: patArgs(args), input: input)
            let output = result.output.trimmingCharacters(in: .whitespacesAndNewlines)
            addLog("PAT", "pat compose → " + (output.isEmpty ? L("(brak komunikatu)") : output))
            // „Message posted” Pat wypisuje dopiero po zapisaniu wiadomości w skrzynce
            // nadawczej; kod wyjścia bywa wtedy niezerowy, więc liczy się ten napis.
            if !PatOutput.posted(output) {
                return output.isEmpty ? L("Pat zakończył pracę z kodem %d.", result.status) : output
            }
        } catch {
            return error.localizedDescription
        }
        // Adresaci trafiają do książki adresowej (podpowiedzi przy pisaniu).
        if rememberRecipients {
            addressBook.recordUse(recipients + copies)
        }
        await reloadMailbox()
        return nil
    }
}
