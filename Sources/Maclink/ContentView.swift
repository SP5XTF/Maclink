import SwiftUI

enum SidebarItem: Hashable {
    case folder(MailFolder)
    case contacts
    case stations
    case favorites
    case schedule
    case p2p
    case chat
    case history
    case monitor
    case log
    case settings
}

struct ContentView: View {
    @EnvironmentObject var model: AppModel
    @State private var creatingFolder = false
    @State private var folderToRename: MailFolder?
    @State private var folderToDelete: MailFolder?
    @State private var folderName = ""
    @State private var selection: SidebarItem? = .folder(.inbox)

    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                Section(L("Poczta")) {
                    ForEach(MailFolder.allCases) { folder in
                        FolderRow(folder: folder)
                            .tag(SidebarItem.folder(folder))
                    }
                    ForEach(model.customFolders) { folder in
                        FolderRow(folder: folder)
                            .tag(SidebarItem.folder(folder))
                            .contextMenu {
                                Button(L("Zmień nazwę…")) { folderToRename = folder; folderName = folder.title }
                                Button(L("Usuń folder"), role: .destructive) { folderToDelete = folder }
                            }
                    }
                    Button {
                        folderName = ""
                        creatingFolder = true
                    } label: {
                        SidebarLabel(title: L("Nowy folder…"), icon: "folder.badge.plus")
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                    SidebarLabel(title: L("Kontakty"), icon: "person.2")
                        .tag(SidebarItem.contacts)
                }
                Section("Radio") {
                    SidebarLabel(title: L("Stacje RMS"), icon: "antenna.radiowaves.left.and.right")
                        .tag(SidebarItem.stations)
                    SidebarLabel(title: L("Ulubione"), icon: "star")
                        .tag(SidebarItem.favorites)
                    SidebarLabel(title: L("Połączenia cykliczne"), icon: "timer")
                        .tag(SidebarItem.schedule)
                    SidebarLabel(title: "P2P", icon: "person.line.dotted.person")
                        .tag(SidebarItem.p2p)
                    SidebarLabel(title: L("Czat"), icon: "bubble.left.and.bubble.right")
                        .tag(SidebarItem.chat)
                    SidebarLabel(title: L("Historia połączeń"), icon: "clock.arrow.circlepath")
                        .tag(SidebarItem.history)
                    SidebarLabel(title: L("Modem"), icon: "waveform")
                        .tag(SidebarItem.monitor)
                    SidebarLabel(title: "Log", icon: "doc.plaintext")
                        .tag(SidebarItem.log)
                    SidebarLabel(title: L("Ustawienia"), icon: "gearshape")
                        .tag(SidebarItem.settings)
                }
            }
            .navigationSplitViewColumnWidth(min: 170, ideal: 200, max: 260)
        } detail: {
            VStack(spacing: 0) {
                if let release = model.availableUpdate {
                    UpdateBanner(release: release)
                    Divider()
                }
                DetailArea(item: selection ?? .folder(.inbox))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                Divider()
                StatusBar()
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Text(L("Radio:"))
                    .font(.callout)
                    .foregroundColor(.secondary)
                ToolbarProfileMenu()

                Divider()

                ToolbarActionButton(
                    icon: "square.and.pencil",
                    title: L("Nowa\nwiadomość")
                ) {
                    model.newMessage()
                }
                .help(L("Napisz nową wiadomość"))

                ToolbarActionButton(
                    icon: "location.circle",
                    title: L("Raport\npozycji")
                ) {
                    model.showPositionReport = true
                }
                .help(L("Wyślij raport pozycji do Winlink"))

                Divider()

                if model.sessionActive {
                    ToolbarActionButton(
                        icon: "stop.circle.fill",
                        title: L("Rozłącz"),
                        tint: .red
                    ) {
                        model.cancelSession()
                    }
                    .help(L("Zakończ połączenie"))
                } else {
                    ToolbarActionButton(
                        icon: "antenna.radiowaves.left.and.right",
                        title: radioTitle,
                        tint: .accentColor
                    ) {
                        model.connectFavorite()
                    }
                    .help(L("Połącz przez radio ze stacją domyślną"))
                }

                ToolbarActionButton(
                    icon: "cable.connector",
                    title: L("Telnet\n(internet)")
                ) {
                    model.connectTelnet()
                }
                .disabled(model.sessionActive)
                .help(L("Wymień pocztę przez internet (telnet), bez radia"))
            }
        }
        .sheet(item: $model.draft) { draft in
            ComposeView(draft: draft)
                .environmentObject(model)
        }
        .sheet(isPresented: $model.showPositionReport) {
            PositionReportView()
                .environmentObject(model)
        }
        .alert(L("Nowy folder"), isPresented: $creatingFolder) {
            TextField(L("Nazwa folderu"), text: $folderName)
            Button(L("Utwórz")) {
                if let folder = model.createFolder(named: folderName) {
                    selection = .folder(folder)
                }
            }
            Button(L("Anuluj"), role: .cancel) {}
        }
        .alert(L("Zmień nazwę folderu"), isPresented: Binding(
            get: { folderToRename != nil },
            set: { if !$0 { folderToRename = nil } }
        )) {
            TextField(L("Nazwa folderu"), text: $folderName)
            Button(L("Zmień")) {
                if let folder = folderToRename {
                    model.renameFolder(folder, to: folderName)
                    selection = .folder(.custom(folderName.trimmingCharacters(in: .whitespaces)))
                }
                folderToRename = nil
            }
            Button(L("Anuluj"), role: .cancel) { folderToRename = nil }
        }
        .alert(L("Usunąć folder?"), isPresented: Binding(
            get: { folderToDelete != nil },
            set: { if !$0 { folderToDelete = nil } }
        )) {
            Button(L("Usuń"), role: .destructive) {
                if let folder = folderToDelete {
                    model.deleteFolder(folder)
                    selection = .folder(.archive)
                }
                folderToDelete = nil
            }
            Button(L("Anuluj"), role: .cancel) { folderToDelete = nil }
        } message: {
            Text(L("Wiadomości z folderu „%@” zostaną przeniesione do Archiwum.", folderToDelete?.title ?? ""))
        }
        .background(
            // Osobne widoki-nośniki, bo kilka .sheet na jednym widoku bywa zawodne.
            Color.clear
                .sheet(isPresented: $model.showAccountSetup) {
                    AccountSetupView()
                        .environmentObject(model)
                }
        )
        .background(
            Color.clear
                .sheet(isPresented: $model.showPasswordChange) {
                    ChangePasswordView()
                        .environmentObject(model)
                }
        )
        .background(
            Color.clear
                .sheet(isPresented: $model.showHybrid) {
                    HybridView()
                        .environmentObject(model)
                }
        )
        .task {
            if !model.accountReady {
                model.showAccountSetup = true
            }
        }
    }

    /// Podpis przycisku radia: „Radio” i stacja domyślna w drugiej linii.
    private var radioTitle: String {
        let call = model.settings.favoriteCallsign
        return call.isEmpty ? L("Radio\n—") : L("Radio\n%@", call)
    }
}

struct FolderRow: View {
    let folder: MailFolder
    @EnvironmentObject var model: AppModel

    var body: some View {
        HStack {
            SidebarLabel(title: folder.title, icon: folder.icon)
            Spacer()
            if let badge = badgeText {
                Text(badge)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }

    private var badgeText: String? {
        switch folder {
        case .inbox:
            let unread = model.unreadCount
            return unread > 0 ? String(unread) : nil
        case .outbox:
            let waiting = model.messages(in: .outbox).count
            return waiting > 0 ? String(waiting) : nil
        default:
            return nil
        }
    }
}

struct DetailArea: View {
    let item: SidebarItem

    var body: some View {
        switch item {
        case .folder(let folder):
            MailFolderView(folder: folder)
        case .stations:
            StationsView()
        case .monitor:
            ModemMonitorView()
        case .contacts:
            ContactsView()
        case .favorites:
            FavoritesView()
        case .schedule:
            AutoConnectView()
        case .p2p:
            P2PView()
        case .chat:
            ChatView()
        case .history:
            HistoryView()
        case .log:
            LogView()
        case .settings:
            SettingsView()
        }
    }
}

/// Duży przycisk paska narzędzi: wyraźna ikona i podpis w jednej lub dwóch liniach,
/// żeby od razu było widać, czy łączymy się przez radio, czy przez internet.
struct ToolbarActionButton: View {
    let icon: String
    let title: String
    var tint: Color = .primary
    let action: () -> Void

    @Environment(\.isEnabled) private var isEnabled

    init(icon: String, title: String, tint: Color = .primary, action: @escaping () -> Void) {
        self.icon = icon
        self.title = title
        self.tint = tint
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Image(systemName: icon)
                    .font(.system(size: 20, weight: .medium))
                    .foregroundColor(isEnabled ? tint : .secondary)
                    .frame(height: 22)
                Text(title)
                    .font(.system(size: 9.5, weight: .medium))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .fixedSize()
            }
            .frame(minWidth: 58)
            .padding(.vertical, 2)
            .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
    }
}

/// Pozycja paska bocznego z ikoną w ramce o stałej wielkości. Szerokie symbole
/// (np. folder z plusem, dwie osoby w P2P) nie wychodzą wtedy poza lewą krawędź.
struct SidebarLabel: View {
    let title: String
    let icon: String

    var body: some View {
        Label {
            Text(title)
        } icon: {
            Image(systemName: icon)
                .resizable()
                .scaledToFit()
                .frame(width: 18, height: 16)
                .frame(width: 22, alignment: .center)
        }
    }
}
