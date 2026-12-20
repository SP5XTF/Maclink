import AppKit
import SwiftUI

/// Autor i podziękowania: okno „O programie Maclink”, pomoc i README.
enum AboutInfo {
    static let author = "Tomasz SP5XTF"
    static let thanks = "Tomasz SP5BOM"

    static var authorLine: String { L("Autor: %@", author) }
    static var thanksLine: String { L("Podziękowania dla %@ za wsparcie, testy i pomysły w rozwoju aplikacji.", thanks) }

    /// Tekst pod nazwą i wersją w standardowym oknie „O programie”.
    static func credits() -> NSAttributedString {
        let center = NSMutableParagraphStyle()
        center.alignment = .center
        center.paragraphSpacing = 6
        let body: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 11),
            .foregroundColor: NSColor.labelColor,
            .paragraphStyle: center,
        ]
        let bold: [NSAttributedString.Key: Any] = [
            .font: NSFont.boldSystemFont(ofSize: 11),
            .foregroundColor: NSColor.labelColor,
            .paragraphStyle: center,
        ]
        let small: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 10),
            .foregroundColor: NSColor.secondaryLabelColor,
            .paragraphStyle: center,
        ]
        let text = NSMutableAttributedString()
        text.append(NSAttributedString(string: authorLine + "\n", attributes: bold))
        text.append(NSAttributedString(string: thanksLine + "\n\n", attributes: body))
        text.append(NSAttributedString(string: L("Korzysta z: Pat, XaraNext, Hamlib, VOACAP, ARDOP (ardopcf), Mercury, ION-HF, Data2G. Licencje w pakiecie aplikacji (Contents/Resources)."), attributes: small))
        return text
    }

    static func showPanel() {
        NSApp.orderFrontStandardAboutPanel(options: [
            .credits: credits(),
            NSApplication.AboutPanelOptionKey(rawValue: "Copyright"): "© 2026 \(author)",
        ])
        NSApp.activate(ignoringOtherApps: true)
    }
}
