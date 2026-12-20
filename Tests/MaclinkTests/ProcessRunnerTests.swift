import XCTest
@testable import Maclink

final class ProcessRunnerTests: XCTestCase {

    private func collect(_ process: ManagedProcess, timeout: Double = 10) async -> (lines: [String], status: Int32?) {
        var lines = [String]()
        var status: Int32?
        let deadline = Date().addingTimeInterval(timeout)
        for await event in process.events {
            switch event {
            case .line(let line): lines.append(line)
            case .exit(let code): status = code
            }
            if Date() > deadline { break }
        }
        return (lines, status)
    }

    /// Program wypisujący bez końca linii (jak pytanie Pat w pętli) nie może
    /// zapchać odczytu: tekst jest dzielony na kawałki, a dalsze linie docierają.
    func testRunawayOutputIsSplitIntoBoundedLines() async throws {
        let script = #"i=0; while [ $i -lt 3000 ]; do printf "Answer [c(ontinue), a(bort)]: "; i=$((i+1)); done; echo; echo KONIEC"#
        let process = try ManagedProcess(path: "/bin/sh", arguments: ["-c", script])
        let result = await collect(process)
        XCTAssertEqual(result.status, 0)
        XCTAssertEqual(result.lines.last, "KONIEC")
        XCTAssertTrue(result.lines.allSatisfy { $0.utf8.count <= ManagedProcess.maxLineBytes })
        XCTAssertGreaterThan(result.lines.count, 20)
    }

    /// Z wejściem /dev/null odczyt odpowiedzi od razu się kończy – tak Pat wpadał w pętlę.
    func testClosedInputEndsReadImmediately() async throws {
        let script = #"IFS= read -r answer || exit 3; exit 0"#
        let process = try ManagedProcess(path: "/bin/sh", arguments: ["-c", script])
        let result = await collect(process, timeout: 5)
        XCTAssertEqual(result.status, 3)
    }

    /// Z otwartym wejściem program czeka na odpowiedź, a „a” ją przekazuje.
    func testOpenInputWaitsForAnswer() async throws {
        let script = #"printf 'Answer [c(ontinue), a(bort)]: '; IFS= read -r answer || exit 3; [ "$answer" = a ] && echo ABORT && exit 0; exit 4"#
        let process = try ManagedProcess(path: "/bin/sh", arguments: ["-c", script], keepStdinOpen: true)
        // Gdyby wejście było zamknięte, program skończyłby od razu z kodem 3.
        try await Task.sleep(nanoseconds: 300_000_000)
        process.send("a\n")
        let result = await collect(process, timeout: 5)
        XCTAssertEqual(result.status, 0)
        // Pytanie bez końca linii skleja się z następnym wierszem.
        XCTAssertTrue(result.lines.contains("Answer [c(ontinue), a(bort)]: ABORT"))
    }

    func testPatPromptIsRemovedFromLogLines() {
        XCTAssertEqual(PatOutput.removingPrompts("Answer [c(ontinue), a(bort)]: Answer [c(ontinue), a(bort)]: 2026/11/24 00:16:53 Channel clear"),
                       "2026/11/24 00:16:53 Channel clear")
        XCTAssertEqual(PatOutput.removingPrompts("Answer [c(ontinue), a(bort)]: "), "")
        // Z prawdziwego dziennika (sesja z SP5KAB, kanał zwolnił się w trakcie czekania).
        XCTAssertEqual(PatOutput.removingPrompts("Prompt Aborted - Press ENTER to continue...2026/11/24 00:25:53 Connected to SP5KAB (vara)"),
                       "2026/11/24 00:25:53 Connected to SP5KAB (vara)")
        XCTAssertEqual(PatOutput.removingPrompts("Connected to SP5KAB (vara)"), "Connected to SP5KAB (vara)")
    }

    func testPostedDetection() {
        XCTAssertTrue(PatOutput.posted("Message posted"))
        XCTAssertTrue(PatOutput.posted("WARNING - Message does not validate: x\nMessage posted\n"))
        XCTAssertFalse(PatOutput.posted("open mailbox: permission denied"))
        XCTAssertFalse(PatOutput.posted(""))
    }

    func testChildEnvironmentAddsHomebrew() {
        let env = ChildEnvironment.make(["PAT_X": "1"], base: ["PATH": "/usr/bin:/bin"])
        XCTAssertEqual(env["PATH"], "/usr/bin:/bin:/opt/homebrew/bin:/usr/local/bin")
        XCTAssertEqual(env["PAT_X"], "1")
        XCTAssertEqual(ChildEnvironment.make([:], base: ["PATH": "/opt/homebrew/bin:/usr/bin"])["PATH"],
                       "/opt/homebrew/bin:/usr/bin:/usr/local/bin", "bez powtórzeń")
    }
}
