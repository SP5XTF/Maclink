import SwiftUI

/// Okno pomocy: tematy po lewej, treść po prawej. Język jak w aplikacji.
struct HelpView: View {
    @EnvironmentObject var model: AppModel
    @State private var selection: String? = "start"

    var body: some View {
        // Odczyt ustawienia języka sprawia, że okno odświeża się po jego zmianie.
        let _ = model.settings.language
        let topics = HelpContent.topics(english: Loc.isEnglish)
        NavigationSplitView {
            List(topics, selection: $selection) { topic in
                Label(topic.title, systemImage: topic.icon)
            }
            .navigationSplitViewColumnWidth(min: 180, ideal: 210, max: 260)
        } detail: {
            if let topic = topics.first(where: { $0.id == selection }) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(topic.title)
                            .font(.title.bold())
                        ForEach(Array(topic.blocks.enumerated()), id: \.offset) { _, block in
                            HelpBlockView(block: block)
                        }
                    }
                    .frame(maxWidth: 640, alignment: .leading)
                    .padding(24)
                    .textSelection(.enabled)
                }
            } else {
                Text(topics.first?.title ?? "")
                    .foregroundColor(.secondary)
            }
        }
        .frame(minWidth: 760, minHeight: 520)
    }
}

struct HelpBlockView: View {
    let block: HelpBlock

    var body: some View {
        switch block {
        case .paragraph(let text):
            Text(text)
                .fixedSize(horizontal: false, vertical: true)
        case .heading(let text):
            Text(text)
                .font(.headline)
                .padding(.top, 6)
        case .bullets(let items):
            VStack(alignment: .leading, spacing: 6) {
                ForEach(items, id: \.self) { item in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("•")
                        Text(item)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        case .note(let text):
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "exclamationmark.triangle")
                    .foregroundColor(.orange)
                Text(text)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(10)
            .background(Color.orange.opacity(0.1))
            .cornerRadius(8)
        }
    }
}

/// Pozycja menu Pomoc otwierająca okno pomocy.
struct HelpMenuButton: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button(L("Pomoc Maclink")) {
            openWindow(id: "help")
        }
        .keyboardShortcut("?", modifiers: .command)
    }
}
