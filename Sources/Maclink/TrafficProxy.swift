import Foundation
import Network

/// Porty, przez które Pat rozmawia z modemem za pośrednictwem Maclink.
/// Modem nasłuchuje na swoich domyślnych portach (8300 polecenia, 8301 dane),
/// a Pat łączy się z 8310/8311; Maclink przekazuje ruch i liczy bajty danych.
enum ModemPorts {
    static let modemCommand: UInt16 = 8300
    static let patCommand: UInt16 = 8310
}

/// Przekaźnik TCP 127.0.0.1:listenPort → 127.0.0.1:targetPort.
/// `onBytes` dostaje liczbę bajtów: (do modemu, z modemu).
final class TCPRelay: @unchecked Sendable {
    private let listenPort: UInt16
    private let targetPort: UInt16
    private let onBytes: @Sendable (Int, Int) -> Void
    /// Dane płynące z modemu (np. odpowiedzi na kanale poleceń), do odczytu stanu.
    private let onModemData: (@Sendable (Data) -> Void)?
    private let queue = DispatchQueue(label: "maclink.relay")
    private var listener: NWListener?
    private var connections: [NWConnection] = []

    init(listenPort: UInt16, targetPort: UInt16,
         onModemData: (@Sendable (Data) -> Void)? = nil,
         onBytes: @escaping @Sendable (Int, Int) -> Void) {
        self.listenPort = listenPort
        self.targetPort = targetPort
        self.onModemData = onModemData
        self.onBytes = onBytes
    }

    func start() throws {
        let parameters = NWParameters.tcp
        parameters.allowLocalEndpointReuse = true
        parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: NWEndpoint.Port(rawValue: listenPort)!)
        let listener = try NWListener(using: parameters)
        listener.newConnectionHandler = { [weak self] inbound in
            self?.accept(inbound)
        }
        listener.start(queue: queue)
        self.listener = listener
    }

    func stop() {
        queue.async {
            self.listener?.cancel()
            self.listener = nil
            for connection in self.connections {
                connection.cancel()
            }
            self.connections.removeAll()
        }
    }

    private func accept(_ inbound: NWConnection) {
        let outbound = NWConnection(
            host: "127.0.0.1",
            port: NWEndpoint.Port(rawValue: targetPort)!,
            using: .tcp
        )
        connections += [inbound, outbound]
        let closeBoth: @Sendable () -> Void = {
            inbound.cancel()
            outbound.cancel()
        }
        let failureHandler: @Sendable (NWConnection.State) -> Void = { state in
            switch state {
            case .failed, .cancelled:
                closeBoth()
            default:
                break
            }
        }
        inbound.stateUpdateHandler = failureHandler
        outbound.stateUpdateHandler = failureHandler
        outbound.start(queue: queue)
        inbound.start(queue: queue)
        pump(from: inbound, to: outbound, toModem: true, close: closeBoth)
        pump(from: outbound, to: inbound, toModem: false, close: closeBoth)
    }

    private func pump(from source: NWConnection, to target: NWConnection, toModem: Bool, close: @escaping @Sendable () -> Void) {
        source.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] data, _, isComplete, error in
            guard let self else { return }
            if let data, !data.isEmpty {
                self.onBytes(toModem ? data.count : 0, toModem ? 0 : data.count)
                if !toModem {
                    self.onModemData?(data)
                }
                target.send(content: data, completion: .contentProcessed { sendError in
                    if sendError != nil { close() }
                })
            }
            if isComplete || error != nil {
                close()
                return
            }
            self.pump(from: source, to: target, toModem: toModem, close: close)
        }
    }
}
