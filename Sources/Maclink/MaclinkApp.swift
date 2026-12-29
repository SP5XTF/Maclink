import SwiftUI
import AppKit
import UserNotifications

/// Zachowanie aplikacji przy zamykaniu: zamknięcie okna kończy program, a przed
/// wyjściem modem, Pat i rigctld są zatrzymywane, żeby nie zostały w tle.
final class AppDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
    weak var model: AppModel?

    func applicationDidFinishLaunching(_ notification: Notification) {
        UNUserNotificationCenter.current().delegate = self
        MailNotifier.requestAuthorization()
    }

    /// Powiadomienie o poczcie także wtedy, gdy Maclink jest na wierzchu.
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound, .list])
    }

    /// Kliknięcie powiadomienia o nowej wersji otwiera stronę wydania.
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        if let link = response.notification.request.content.userInfo["url"] as? String,
           let url = URL(string: link), url.scheme == "https", url.host == "github.com" {
            NSWorkspace.shared.open(url)
        }
        completionHandler()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let model else { return .terminateNow }
        Task { @MainActor in
            await model.prepareForQuit()
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }
}

@main
struct MaclinkApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup("Maclink") {
            ContentView()
                .environmentObject(model)
                .frame(minWidth: 1060, minHeight: 640)
                .onAppear {
                    appDelegate.model = model
                    NSApp.setActivationPolicy(.regular)
                    NSApp.activate(ignoringOtherApps: true)
                }
                .task {
                    await model.reloadMailbox()
                    model.startUpdateChecks()
                }
                .alert(L("Aktualizacje"), isPresented: Binding(
                    get: { model.updateMessage != nil && model.updateMessage != L("Sprawdzam…") },
                    set: { if !$0 { model.updateMessage = nil } }
                )) {
                    Button("OK") { model.updateMessage = nil }
                } message: {
                    Text(model.updateMessage ?? "")
                }
                .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                    model.refreshAudioDevices()
                    model.refreshSerialPorts()
                    Task { await model.reloadMailbox() }
                }
                .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in
                    model.shutdown()
                }
        }
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button(L("O programie Maclink")) { AboutInfo.showPanel() }
                CheckForUpdatesButton(model: model)
            }
            CommandGroup(replacing: .help) {
                HelpMenuButton()
                TesterReportButton()
            }
        }

        Window(L("Pomoc Maclink"), id: "help") {
            HelpView()
                .environmentObject(model)
        }

        Window(L("Raport dla autora"), id: "report") {
            TesterReportView()
                .environmentObject(model)
        }
        .windowResizability(.contentMinSize)
    }
}
