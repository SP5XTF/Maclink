import SwiftUI
import AppKit

struct MailFolderView: View {
    let folder: MailFolder
    @EnvironmentObject var model: AppModel
    /// Zaznaczenie wielu wiadomości: Shift (zakres) i Cmd (pojedyncze).
    @State private var selection = Set<String>()
    @State private var query = ""

    private var sort: Binding<MessageSort> {
        Binding(get: { model.mailSort(for: folder) },
                set: { model.setMailSort($0, for: folder) })
    }

    var body: some View {
        let messages = MessageFilter.apply(model.messages(in: folder), query: query, sort: model.mailSort(for: folder))
        let selected = messages.filter { selection.contains($0.id) }
        HSplitView {
            VStack(spacing: 0) {
                HStack {
                    Text(folder.title)
                        .font(.headline)
                    Spacer()
                    Button {
                        Task { await model.reloadMailbox() }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .help(L("Odśwież skrzynkę"))
                }
                .padding(10)

                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(.secondary)
                    TextField(L("Szukaj w folderze"), text: $query)
                        .textFieldStyle(.roundedBorder)
                    Picker("", selection: sort) {
                        ForEach(MessageSort.allCases) { option in
                            Text(option.title).tag(option)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 150)
                    .help(L("Sortowanie"))
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 8)

                if let error = model.mailboxError {
                    Text(error)
                        .font(.callout)
                        .foregroundColor(.orange)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                if messages.isEmpty {
                    Text(emptyText)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List(messages, selection: $selection) { message in
                        MessageRow(message: message)
                    }
                    // Menu podręczne działa na całym zaznaczeniu (albo na klikniętej wiadomości).
                    .contextMenu(forSelectionType: String.self) { ids in
                        let targets = messages.filter { ids.contains($0.id) }
                        if targets.count == 1, let one = targets.first, one.folder == .outbox {
                            Button(L("Edytuj")) { model.edit(one) }
                        }
                        if !targets.isEmpty {
                            Menu(L("Przenieś do")) {
                                ForEach(model.moveTargets(from: folder)) { target in
                                    Button {
                                        model.move(targets, to: target)
                                        selection.removeAll()
                                    } label: {
                                        Label(target.title, systemImage: target.icon)
                                    }
                                }
                            }
                            Divider()
                            Button(targets.count == 1 ? L("Usuń") : L("Usuń zaznaczone (%ld)", targets.count), role: .destructive) {
                                model.delete(targets)
                                selection.removeAll()
                            }
                        }
                    }
                    // Klawisz Delete usuwa zaznaczone.
                    .onDeleteCommand {
                        model.delete(selected)
                        selection.removeAll()
                    }
                }
            }
            .frame(minWidth: 280, idealWidth: 340, maxWidth: 460)

            Group {
                if selected.count == 1, let message = selected.first {
                    MessageDetailView(message: message)
                } else if selected.count > 1 {
                    BulkActionsView(folder: folder, messages: selected) {
                        selection.removeAll()
                    }
                } else {
                    Text(L("Wybierz wiadomość z listy"))
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(minWidth: 380)
        }
        .onChange(of: selection) { ids in
            if ids.count == 1, let id = ids.first {
                model.markRead(id, in: folder)
            }
        }
        .onChange(of: folder) { _ in
            selection.removeAll()
            query = ""
        }
    }

    private var emptyText: String {
        if !query.trimmingCharacters(in: .whitespaces).isEmpty {
            return L("Brak wiadomości pasujących do „%@”.", query)
        }
        switch folder {
        case .inbox: return L("Brak wiadomości. Połącz się, żeby pobrać pocztę.")
        case .outbox: return L("Nic nie czeka na wysłanie.")
        case .sent: return L("Brak wysłanych wiadomości.")
        case .archive: return L("Archiwum jest puste.")
        default: return L("Folder jest pusty. Wiadomości przeniesiesz tu z menu podręcznego (prawy przycisk myszy).")
        }
    }
}

struct MessageRow: View {
    let message: MailMessage

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                if message.unread {
                    Circle()
                        .fill(Color.accentColor)
                        .frame(width: 8, height: 8)
                }
                Text(message.counterpart.isEmpty ? L("(brak adresu)") : message.counterpart)
                    .fontWeight(message.unread ? .bold : .regular)
                    .lineLimit(1)
                Spacer()
                Text(message.dateText)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            HStack(spacing: 4) {
                if message.folder == .outbox, message.body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundColor(.orange)
                        .help(L("Pusta treść: Pat nie wyśle tej wiadomości. Otwórz ją do edycji i dopisz treść."))
                }
                if message.p2pOnly {
                    Text("P2P")
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 4)
                        .background(RoundedRectangle(cornerRadius: 3).stroke(Color.secondary))
                        .foregroundColor(.secondary)
                }
                if !message.attachments.isEmpty {
                    Image(systemName: "paperclip")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Text(message.subject.isEmpty ? L("(bez tematu)") : message.subject)
                    .font(.callout)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, 3)
    }
}

struct MessageDetailView: View {
    let message: MailMessage
    @EnvironmentObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                Text(message.subject.isEmpty ? L("(bez tematu)") : message.subject)
                    .font(.title3.bold())
                    .textSelection(.enabled)
                HeaderLine(label: L("Od"), value: message.from)
                HeaderLine(label: L("Do"), value: message.to.joined(separator: ", "))
                if !message.cc.isEmpty {
                    HeaderLine(label: L("DW"), value: message.cc.joined(separator: ", "))
                }
                HeaderLine(label: L("Data"), value: message.dateText)

                HStack {
                    if message.folder == .inbox || message.folder == .archive {
                        Button(L("Odpowiedz")) { model.reply(to: message) }
                    }
                    if message.folder == .inbox || message.folder == .sent {
                        Button(L("Archiwizuj")) { model.archive(message) }
                    }
                    if message.folder == .outbox {
                        Button(L("Edytuj")) { model.edit(message) }
                    } else {
                        MoveMenu(message: message)
                            .fixedSize()
                    }
                    Button(L("Usuń"), role: .destructive) { model.delete(message) }
                    Spacer()
                }
                .padding(.top, 4)
            }
            .padding(12)

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text(message.body)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    if !message.attachments.isEmpty {
                        Divider()
                        Text(L("Załączniki"))
                            .font(.headline)
                        ForEach(message.attachments) { attachment in
                            HStack {
                                Image(systemName: "paperclip")
                                Text(attachment.name)
                                Text(ByteCountFormatter.string(fromByteCount: Int64(attachment.data.count), countStyle: .file))
                                    .foregroundColor(.secondary)
                                Spacer()
                                Button(L("Zapisz…")) { save(attachment) }
                            }
                        }
                    }
                }
                .padding(12)
            }
        }
    }

    @MainActor
    private func save(_ attachment: MailAttachment) {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = attachment.name
        if panel.runModal() == .OK, let url = panel.url {
            do {
                try attachment.data.write(to: url)
            } catch {
                model.addLog("APP", L("BŁĄD zapisu załącznika: %@", error.localizedDescription))
            }
        }
    }
}

struct HeaderLine: View {
    let label: String
    let value: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(label)
                .foregroundColor(.secondary)
                .frame(width: 40, alignment: .leading)
            Text(value)
                .textSelection(.enabled)
        }
        .font(.callout)
    }
}

// MARK: - Pisanie wiadomości

struct ComposeView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var to: String
    @State private var cc: String
    @State private var subject: String
    @State private var messageBody: String
    @State private var attachmentPaths: [String]
    @State private var p2pOnly: Bool
    @State private var errorText: String?
    @State private var sending = false

    private let replacing: MailMessage?

    init(draft: Draft) {
        _to = State(initialValue: draft.to)
        _cc = State(initialValue: draft.cc)
        _subject = State(initialValue: draft.subject)
        _messageBody = State(initialValue: draft.body)
        _attachmentPaths = State(initialValue: draft.attachmentPaths)
        _p2pOnly = State(initialValue: draft.p2pOnly)
        replacing = draft.replacing
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(replacing == nil ? L("Nowa wiadomość") : L("Edycja wiadomości z „Do wysłania”"))
                .font(.headline)

            AddressField(label: L("Do"), prompt: L("znak albo adres e-mail; kilka po przecinku"), text: $to)
            AddressField(label: L("DW"), prompt: L("opcjonalnie"), text: $cc)
            ComposeField(label: L("Temat"), prompt: "", text: $subject)

            TextEditor(text: $messageBody)
                .font(.body)
                .frame(minHeight: 220)
                .overlay(
                    RoundedRectangle(cornerRadius: 4)
                        .stroke(Color.gray.opacity(0.3))
                )

            if !Latin1.isEncodable(subject + messageBody) {
                Text(L("Winlink przesyła tylko znaki zachodnioeuropejskie. Polskie litery (ą, ę, ł, ś, ż…) zostaną przy wysyłce zamienione na a, e, l, s, z."))
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack {
                Button(L("Dodaj załącznik…")) { pickAttachments() }
                if !attachmentPaths.isEmpty {
                    Text(attachmentPaths.map { ($0 as NSString).lastPathComponent }.joined(separator: ", "))
                        .font(.caption)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Button(L("Usuń załączniki")) { attachmentPaths = [] }
                }
                Spacer()
                Toggle(L("Tylko P2P"), isOn: $p2pOnly)
                    .help(L("Wiadomość pójdzie tylko bezpośrednio do adresata przy połączeniu P2P, nigdy przez bramkę do serwera Winlink. Adresatem musi być znak drugiej stacji."))
            }

            if let errorText {
                Text(errorText)
                    .font(.callout)
                    .foregroundColor(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack {
                if sending {
                    ProgressView().controlSize(.small)
                    Text(L("Zapisuję wiadomość…"))
                        .font(.callout)
                        .foregroundColor(.secondary)
                }
                Spacer()
                Button(L("Anuluj")) { close() }
                    .keyboardShortcut(.cancelAction)
                    .disabled(sending)
                Button(L("Do wysłania")) { submit() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(sending)
            }
        }
        .padding(16)
        .frame(minWidth: 560, minHeight: 460)
    }

    @MainActor
    private func pickAttachments() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        if panel.runModal() == .OK {
            attachmentPaths += panel.urls.map { $0.path }
        }
    }

    @MainActor
    private func submit() {
        // Jedno kliknięcie = jedna wiadomość, nawet przy szybkim klikaniu.
        guard !sending else { return }
        sending = true
        errorText = nil
        Task { @MainActor in
            let failure = await model.post(to: to, cc: cc, subject: subject, body: messageBody, attachmentPaths: attachmentPaths, p2pOnly: p2pOnly)
            if let failure {
                sending = false
                errorText = failure
            } else {
                // Nowa wersja zapisana – dopiero teraz usuwamy poprzednią.
                if let replacing {
                    model.finishEditing(replacing)
                }
                model.sessionStatus = L("Wiadomość czeka w „Do wysłania”")
                close()
            }
        }
    }

    /// Zamyka okno pisania. Okno jest powiązane z `model.draft`, więc samo `dismiss()`
    /// po odświeżeniu skrzynki potrafiło nie zadziałać – stąd jawne wyczyszczenie szkicu.
    @MainActor
    private func close() {
        model.draft = nil
        dismiss()
    }
}

struct ComposeField: View {
    let label: String
    let prompt: String
    @Binding var text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label)
                .foregroundColor(.secondary)
                .frame(width: 64, alignment: .leading)
            TextField(prompt, text: $text)
                .textFieldStyle(.roundedBorder)
        }
    }
}

/// Pole adresatów z podpowiedziami z książki adresowej.
struct AddressField: View {
    @EnvironmentObject var model: AppModel
    let label: String
    let prompt: String
    @Binding var text: String
    @FocusState private var focused: Bool

    var body: some View {
        let suggestions = focused
            ? model.addressBook.suggestions(for: AddressBook.currentToken(in: text), excluding: AddressBook.completedAddresses(in: text))
            : []
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline) {
                Text(label)
                    .foregroundColor(.secondary)
                    .frame(width: 64, alignment: .leading)
                TextField(prompt, text: $text)
                    .textFieldStyle(.roundedBorder)
                    .focused($focused)
            }
            if !suggestions.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(suggestions) { contact in
                        Button {
                            text = AddressBook.complete(field: text, with: contact.address)
                        } label: {
                            Text(contact.label)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.vertical, 3)
                                .padding(.horizontal, 6)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .background(RoundedRectangle(cornerRadius: 5).fill(Color(nsColor: .controlBackgroundColor)))
                .overlay(RoundedRectangle(cornerRadius: 5).stroke(Color.gray.opacity(0.3)))
                .padding(.leading, 72)
            }
        }
    }
}

/// Podmenu „Przenieś do” z folderami Pat i własnymi.
struct MoveMenu: View {
    @EnvironmentObject var model: AppModel
    let message: MailMessage

    var body: some View {
        Menu(L("Przenieś do")) {
            ForEach(model.moveTargets(from: message.folder)) { target in
                Button {
                    model.move(message, to: target)
                } label: {
                    Label(target.title, systemImage: target.icon)
                }
            }
        }
    }
}

/// Panel dla kilku zaznaczonych wiadomości: przeniesienie albo usunięcie naraz.
struct BulkActionsView: View {
    @EnvironmentObject var model: AppModel
    let folder: MailFolder
    let messages: [MailMessage]
    let done: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "tray.full")
                .font(.system(size: 40))
                .foregroundColor(.secondary)
            Text(L("Zaznaczono %ld wiadomości", messages.count))
                .font(.title3)
            Text(L("Shift zaznacza zakres, Cmd pojedyncze wiadomości."))
                .font(.caption)
                .foregroundColor(.secondary)
            HStack {
                if folder == .inbox || folder == .sent {
                    Button(L("Archiwizuj")) {
                        model.move(messages, to: .archive)
                        done()
                    }
                }
                Menu(L("Przenieś do")) {
                    ForEach(model.moveTargets(from: folder)) { target in
                        Button {
                            model.move(messages, to: target)
                            done()
                        } label: {
                            Label(target.title, systemImage: target.icon)
                        }
                    }
                }
                .fixedSize()
                Button(L("Usuń zaznaczone (%ld)", messages.count), role: .destructive) {
                    model.delete(messages)
                    done()
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
