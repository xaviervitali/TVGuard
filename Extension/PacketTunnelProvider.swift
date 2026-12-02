import Foundation
import NetworkExtension
import os
import WireGuardKit

private let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "TVGuard", category: "tunnel")

enum TunnelError: LocalizedError {
    case missingConfiguration
    case unsupportedProtocol
    case invalidConfiguration(String)
    case adapter(String)

    var errorDescription: String? {
        switch self {
        case .missingConfiguration: return String(localized: "The VPN profile has no configuration.")
        case .unsupportedProtocol: return String(localized: "This VPN protocol is not supported yet.")
        case .invalidConfiguration(let reason): return String(localized: "Invalid configuration: \(reason)")
        case .adapter(let reason): return String(localized: "Could not start the tunnel: \(reason)")
        }
    }
}

final class PacketTunnelProvider: NEPacketTunnelProvider {

    private lazy var adapter = WireGuardAdapter(with: self) { level, message in
        switch level {
        case .verbose: log.debug("\(message, privacy: .public)")
        case .error: log.error("\(message, privacy: .public)")
        }
    }

    override func startTunnel(options: [String: NSObject]?, completionHandler: @escaping (Error?) -> Void) {
        guard let proto = protocolConfiguration as? NETunnelProviderProtocol,
              let text = proto.storedConfig else {
            completionHandler(TunnelError.missingConfiguration)
            return
        }

        // Future engines (OpenVPN) plug in here, keyed on the stored protocol.
        guard proto.storedKind == .wireguard else {
            completionHandler(TunnelError.unsupportedProtocol)
            return
        }

        let configuration: TunnelConfiguration
        do {
            configuration = try TunnelConfiguration(fromWgQuickConfig: text)
        } catch {
            completionHandler(TunnelError.invalidConfiguration(String(describing: error)))
            return
        }

        adapter.start(tunnelConfiguration: configuration) { error in
            if let error {
                log.error("WireGuard start failed: \(String(describing: error), privacy: .public)")
                completionHandler(TunnelError.adapter(String(describing: error)))
            } else {
                log.info("WireGuard tunnel up on \(self.adapter.interfaceName ?? "?", privacy: .public)")
                completionHandler(nil)
            }
        }
    }

    override func stopTunnel(with reason: NEProviderStopReason, completionHandler: @escaping () -> Void) {
        adapter.stop { error in
            if let error {
                log.error("WireGuard stop failed: \(String(describing: error), privacy: .public)")
            }
            completionHandler()
        }
    }
}
