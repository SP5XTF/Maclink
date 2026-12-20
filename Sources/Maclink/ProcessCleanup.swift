import Foundation

/// Proces widoczny w `ps`.
struct RunningProcess: Equatable {
    let pid: Int32
    let ppid: Int32
    let path: String

    var name: String { (path as NSString).lastPathComponent }
}

/// Sprzątanie po programach pomocniczych (modem, Pat, rigctld), które przeżyły
/// poprzednie uruchomienie Maclink, np. po jego awaryjnym zamknięciu. Taki
/// osierocony modem trzyma porty 8300/8301 i nowy modem nie może wystartować.
enum ProcessCleanup {
    static let helperNames: Set<String> = ["xara", "pat", "rigctld", "mercury", "ionhf", "data2g-host", "ardopcf"]

    /// Porty, na których modem nasłuchuje: polecenia, dane i KISS.
    static let modemPorts: [UInt16] = [8300, 8301, 8100, 8515, 8516]

    /// Odczyt `ps -axo pid=,ppid=,comm=`.
    static func parsePS(_ text: String) -> [RunningProcess] {
        text.split(whereSeparator: \.isNewline).compactMap { line in
            let parts = line.split(separator: " ", maxSplits: 2, omittingEmptySubsequences: true)
            guard parts.count == 3, let pid = Int32(parts[0]), let ppid = Int32(parts[1]) else { return nil }
            return RunningProcess(pid: pid, ppid: ppid, path: String(parts[2]).trimmingCharacters(in: .whitespaces))
        }
    }

    /// Osierocone programy pomocnicze z dowolnej kopii Maclink.app
    /// (rodzicem jest launchd, PID 1, bo Maclink, który je uruchomił, już nie działa).
    static func orphanedHelpers(in processes: [RunningProcess]) -> [RunningProcess] {
        processes.filter {
            $0.ppid == 1
                && helperNames.contains($0.name)
                && $0.path.contains("Maclink") && $0.path.contains(".app/Contents/MacOS/")
        }
    }

    /// Czy ktoś nasłuchuje na porcie TCP na tym komputerze (próba połączenia).
    ///
    /// Wcześniej sprawdzane było, czy port da się zająć (bind). To dawało fałszywe alarmy:
    /// po zakończeniu modemu jego zamknięte połączenia na porcie 8300 zostają przez
    /// pewien czas w stanie TIME_WAIT, bind się nie udaje, choć nikt już nie nasłuchuje,
    /// a modem sam uruchomiłby się bez problemu.
    static func isListening(_ port: UInt16) -> Bool {
        let fd = socket(AF_INET, SOCK_STREAM, 0)
        guard fd >= 0 else { return false }
        defer { close(fd) }
        var addr = sockaddr_in()
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_addr.s_addr = inet_addr("127.0.0.1")
        addr.sin_port = port.bigEndian
        let result = withUnsafePointer(to: &addr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                connect(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        return result == 0
    }

    static func busyModemPorts() -> [UInt16] {
        modemPorts.filter { isListening($0) }
    }
}
