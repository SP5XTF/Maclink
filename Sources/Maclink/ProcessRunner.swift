import Foundation
import Darwin

enum ProcessEvent {
    case line(String)
    case exit(Int32)
}

/// Proces potomny (xara albo pat) z wyjściem dzielonym na linie.
/// Zdarzenia są dostarczane w kolejności przez `events`.
final class ManagedProcess: @unchecked Sendable {
    let events: AsyncStream<ProcessEvent>

    private let continuation: AsyncStream<ProcessEvent>.Continuation
    private let process = Process()
    private let pipe = Pipe()
    private let queue = DispatchQueue(label: "maclink.process.output")
    private var pending = Data()
    /// Otwarte wejście programu (gdy `keepStdinOpen`), np. do odpowiedzi „a” dla Pat.
    private var input: Pipe?

    /// Najdłuższa linia przekazywana w całości. Dłuższy tekst bez końca linii jest
    /// dzielony, żeby program wypisujący bez przerwy (np. pytanie Pat w pętli)
    /// nie zapchał pamięci ani nie spowolnił odczytu.
    static let maxLineBytes = 4096

    /// `keepStdinOpen`: wejście programu jest otwartym potokiem zamiast /dev/null.
    /// Pat przy zajętym kanale czyta odpowiedź z wejścia; z /dev/null dostaje od razu
    /// koniec pliku i w pętli bez końca wypisuje pytanie, zapychając wyjście.
    init(path: String, arguments: [String], environment: [String: String] = [:], keepStdinOpen: Bool = false) throws {
        var cont: AsyncStream<ProcessEvent>.Continuation!
        events = AsyncStream<ProcessEvent> { cont = $0 }
        continuation = cont

        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        process.environment = ChildEnvironment.make(environment)
        process.standardOutput = pipe
        process.standardError = pipe
        if keepStdinOpen {
            let stdin = Pipe()
            input = stdin
            process.standardInput = stdin
        } else {
            process.standardInput = FileHandle.nullDevice
        }

        pipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            if data.isEmpty {
                handle.readabilityHandler = nil
                return
            }
            guard let self else { return }
            self.queue.async { self.consume(data) }
        }

        process.terminationHandler = { [weak self] finished in
            guard let self else { return }
            let status = finished.terminationStatus
            self.pipe.fileHandleForReading.readabilityHandler = nil
            try? self.input?.fileHandleForWriting.close()
            self.queue.async {
                let rest = self.pipe.fileHandleForReading.readDataToEndOfFile()
                self.consume(rest)
                self.flush()
                self.continuation.yield(.exit(status))
                self.continuation.finish()
            }
        }

        try process.run()
    }

    var isRunning: Bool { process.isRunning }

    /// Wysyła tekst na wejście programu (tylko przy `keepStdinOpen`).
    func send(_ text: String) {
        guard process.isRunning, let input else { return }
        try? input.fileHandleForWriting.write(contentsOf: Data(text.utf8))
    }

    /// Odpowiednik Ctrl+C: pozwala programowi zamknąć pliki i zwolnić PTT.
    func interrupt() {
        if process.isRunning { process.interrupt() }
    }

    func terminate() {
        if process.isRunning { process.terminate() }
    }

    /// Ostateczność: SIGKILL, gdy program nie reaguje na przerwanie.
    func forceKill() {
        if process.isRunning { _ = Darwin.kill(process.processIdentifier, SIGKILL) }
    }

    private func consume(_ data: Data) {
        guard !data.isEmpty else { return }
        pending.append(data)
        while true {
            let start = pending.startIndex
            if let index = pending.firstIndex(where: { $0 == 0x0A || $0 == 0x0D }),
               pending.distance(from: start, to: index) <= Self.maxLineBytes {
                emit(pending.subdata(in: start..<index))
                pending.removeSubrange(start...index)
            } else if pending.count > Self.maxLineBytes {
                // Bardzo długi tekst bez końca linii: przekazujemy go kawałkami.
                let end = pending.index(start, offsetBy: Self.maxLineBytes)
                emit(pending.subdata(in: start..<end))
                pending.removeSubrange(start..<end)
            } else {
                break
            }
        }
    }

    private func flush() {
        if !pending.isEmpty {
            emit(pending)
            pending = Data()
        }
    }

    private func emit(_ data: Data) {
        let text = String(decoding: data, as: UTF8.self)
        if !text.trimmingCharacters(in: .whitespaces).isEmpty {
            continuation.yield(.line(text))
        }
    }
}

/// Uruchamia program, czeka na zakończenie i zwraca całe wyjście.
/// `input` trafia na standardowe wejście programu (np. treść wiadomości dla `pat compose`),
/// `environment` uzupełnia zmienne środowiska, a po `timeout` sekundach program jest przerywany.
func runCapture(
    path: String,
    arguments: [String],
    input: Data? = nil,
    environment: [String: String] = [:],
    timeout: Double? = nil
) async throws -> (status: Int32, output: String) {
    try await withCheckedThrowingContinuation { continuation in
        DispatchQueue.global(qos: .userInitiated).async {
            let process = Process()
            let outputPipe = Pipe()
            let inputPipe = Pipe()
            process.executableURL = URL(fileURLWithPath: path)
            process.arguments = arguments
            process.environment = ChildEnvironment.make(environment)
            process.standardOutput = outputPipe
            process.standardError = outputPipe
            process.standardInput = input != nil ? inputPipe : FileHandle.nullDevice
            do {
                try process.run()
            } catch {
                continuation.resume(throwing: error)
                return
            }
            if let timeout {
                DispatchQueue.global().asyncAfter(deadline: .now() + timeout) {
                    if process.isRunning { process.terminate() }
                }
            }
            if let input {
                let writer = inputPipe.fileHandleForWriting
                // Wersja rzucająca błąd: gdy program zakończy się przed odczytem, nie przerywa to aplikacji.
                try? writer.write(contentsOf: input)
                try? writer.close()
            }
            let data = outputPipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            let text = String(decoding: data, as: UTF8.self)
            continuation.resume(returning: (process.terminationStatus, text))
        }
    }
}

/// Porządkowanie wyjścia Pat.
enum PatOutput {
    static let busyPrompt = "Answer [c(ontinue), a(bort)]: "
    /// Pat dopisuje to, gdy pytanie o kanał przestaje być aktualne (kanał się zwolnił).
    static let promptAborted = " Prompt Aborted - Press ENTER to continue..."

    /// Czy Pat zapisał wiadomość w skrzynce nadawczej (napis po udanym zapisie,
    /// niezależnie od kodu wyjścia).
    static func posted(_ output: String) -> Bool {
        output.split(whereSeparator: \.isNewline).contains { $0.trimmingCharacters(in: .whitespaces) == "Message posted" }
    }

    /// Usuwa pytania Pat o zajęty kanał (wypisywane bez końca linii).
    static func removingPrompts(_ line: String) -> String {
        line.replacingOccurrences(of: promptAborted, with: "")
            .replacingOccurrences(of: promptAborted.trimmingCharacters(in: .whitespaces), with: "")
            .replacingOccurrences(of: busyPrompt, with: "")
            .replacingOccurrences(of: busyPrompt.trimmingCharacters(in: .whitespaces), with: "")
            .trimmingCharacters(in: .whitespaces)
    }
}

/// Środowisko programów pomocniczych. Aplikacje uruchamiane z Findera mają krótki PATH
/// (bez Homebrew), więc dopisujemy typowe katalogi: dzięki temu Pat znajdzie np. program
/// VOACAP (voacapl) do prognozy jakości ścieżki, jeśli jest zainstalowany.
enum ChildEnvironment {
    static let extraPaths = ["/opt/homebrew/bin", "/usr/local/bin"]

    static func make(_ overrides: [String: String], base: [String: String] = ProcessInfo.processInfo.environment) -> [String: String] {
        var env = base.merging(overrides) { _, new in new }
        var parts = (env["PATH"] ?? "/usr/bin:/bin:/usr/sbin:/sbin").split(separator: ":").map(String.init)
        for path in extraPaths where !parts.contains(path) {
            parts.append(path)
        }
        env["PATH"] = parts.joined(separator: ":")
        return env
    }
}
