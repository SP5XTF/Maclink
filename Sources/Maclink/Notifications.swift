import AppKit
import Foundation
import UserNotifications

/// Powiadomienia macOS o nowej poczcie i liczba nieprzeczytanych na ikonie w Docku.
enum MailNotifier {
    /// Wiadomości, które pojawiły się w „Odebrane” od poprzedniego odczytu skrzynki.
    /// Przy pierwszym odczycie (previous == nil) nic nie jest „nowe”.
    static func newMessages(previous: Set<String>?, current: [MailMessage]) -> [MailMessage] {
        guard let previous else { return [] }
        return current.filter { !previous.contains($0.id) }
    }

    /// Treść powiadomienia: tytuł i do trzech wierszy „nadawca: temat”.
    static func content(for messages: [MailMessage]) -> (title: String, body: String) {
        let title = messages.count == 1 ? L("Nowa wiadomość Winlink") : L("Nowe wiadomości Winlink: %ld", messages.count)
        var lines = messages.prefix(3).map { "\($0.from): \($0.subject)" }
        if messages.count > 3 {
            lines.append(L("i %ld innych", messages.count - 3))
        }
        return (title, lines.joined(separator: "\n"))
    }

    /// Etykieta na ikonie w Docku (nil = bez etykiety).
    static func badge(unread: Int) -> String? {
        unread > 0 ? String(unread) : nil
    }

    static func requestAuthorization() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    static func postChat(title: String, body: String) {
        let notification = UNMutableNotificationContent()
        notification.title = title
        notification.body = body
        notification.sound = .default
        let request = UNNotificationRequest(identifier: "maclink-chat-" + UUID().uuidString, content: notification, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }

    static func post(_ messages: [MailMessage]) {
        guard !messages.isEmpty else { return }
        let text = content(for: messages)
        let notification = UNMutableNotificationContent()
        notification.title = text.title
        notification.body = text.body
        notification.sound = .default
        let request = UNNotificationRequest(identifier: "maclink-mail-" + UUID().uuidString, content: notification, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }
}

extension AppModel {
    /// Po każdym odczycie skrzynki: powiadomienie o nowych wiadomościach i licznik w Docku.
    func noteMailboxReloaded() {
        let inbox = messages(in: .inbox)
        let fresh = MailNotifier.newMessages(previous: knownInboxIDs, current: inbox)
        knownInboxIDs = Set(inbox.map(\.id))
        if !fresh.isEmpty {
            addLog("APP", L("nowa poczta: %ld", fresh.count))
            if settings.notifyNewMail {
                MailNotifier.post(fresh)
            }
        }
        updateDockBadge()
    }

    func updateDockBadge() {
        let unread = settings.notifyNewMail ? messages(in: .inbox).filter(\.unread).count : 0
        NSApp?.dockTile.badgeLabel = MailNotifier.badge(unread: unread)
    }
}
