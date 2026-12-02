import Foundation
import NetworkExtension
import WireGuardKit

/// The VPN protocols TVGuard knows about. Only WireGuard is implemented in V1;
/// OpenVPN is detected so the user gets a clear message instead of a parse error.
enum VPNKind: String, Codable {
    case wireguard
    case openvpn
}

enum ProviderKeys {
    /// Protocol of the stored configuration (`VPNKind.rawValue`).
    static let kind = "kind"
    /// Legacy (pre-Keychain) raw configuration text. New profiles store it in the Keychain
    /// and keep only a persistent reference in `passwordReference`.
    static let config = "config"
}

enum ImportError: LocalizedError {
    case empty
    case openVPNNotSupportedYet
    case unknownFormat
    case invalidWireGuard(String)

    var errorDescription: String? {
        switch self {
        case .empty:
            return String(localized: "The file is empty.")
        case .openVPNNotSupportedYet:
            return String(localized: "OpenVPN (.ovpn) files are not supported yet. Use a WireGuard (.conf) file.")
        case .unknownFormat:
            return String(localized: "This doesn't look like a WireGuard (.conf) or OpenVPN (.ovpn) file.")
        case .invalidWireGuard(let reason):
            return String(localized: "Invalid WireGuard file: \(reason)")
        }
    }
}

/// A configuration file the user sent, validated and ready to be saved as a VPN profile.
struct ImportedConfig {
    let name: String
    let kind: VPNKind
    let text: String

    /// Detects the format from the contents (and the file name as a hint) and validates it.
    init(fileName: String, text: String) throws {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw ImportError.empty }

        let baseName = (fileName as NSString).deletingPathExtension
        self.name = baseName.isEmpty ? "VPN" : baseName
        self.text = trimmed

        let lower = trimmed.lowercased()
        let ext = (fileName as NSString).pathExtension.lowercased()

        if ext == "ovpn" || lower.contains("\nremote ") || lower.hasPrefix("client") || lower.contains("<ca>") {
            // Recognised, but there is no OpenVPN engine in V1.
            throw ImportError.openVPNNotSupportedYet
        }

        guard lower.contains("[interface]") else { throw ImportError.unknownFormat }

        do {
            _ = try TunnelConfiguration(fromWgQuickConfig: trimmed, called: self.name)
        } catch {
            throw ImportError.invalidWireGuard(String(describing: error))
        }
        self.kind = .wireguard
    }
}

extension NETunnelProviderProtocol {
    /// The tunnel extension is embedded in the app with the app's bundle ID plus ".PacketTunnel".
    static let extensionBundleID = (Bundle.main.bundleIdentifier ?? "") + ".PacketTunnel"

    /// Builds a protocol for `imported`, storing its text in the Keychain.
    convenience init(imported: ImportedConfig, serverAddress: String) throws {
        self.init()
        providerBundleIdentifier = Self.extensionBundleID
        providerConfiguration = [ProviderKeys.kind: imported.kind.rawValue]
        passwordReference = try Keychain.save(imported.text)
        self.serverAddress = serverAddress
    }

    var storedKind: VPNKind? {
        (providerConfiguration?[ProviderKeys.kind] as? String).flatMap(VPNKind.init(rawValue:))
    }

    var storedConfig: String? {
        if let reference = passwordReference { return Keychain.load(reference) }
        return providerConfiguration?[ProviderKeys.config] as? String
    }

    /// Removes the Keychain item holding this profile's configuration.
    func deleteStoredConfig() {
        if let reference = passwordReference { Keychain.delete(reference) }
    }
}

extension ImportedConfig {
    /// Text shown as the "server" of the profile in the system VPN settings.
    var serverDescription: String {
        guard let config = try? TunnelConfiguration(fromWgQuickConfig: text, called: name) else { return name }
        let endpoints = config.peers.compactMap { $0.endpoint?.stringRepresentation }
        return endpoints.first ?? name
    }
}
