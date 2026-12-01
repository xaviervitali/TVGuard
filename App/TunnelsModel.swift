import Foundation
import NetworkExtension
import Observation

/// Owns the VPN profiles, which live in the system as `NETunnelProviderManager`s.
@MainActor
@Observable
final class TunnelsModel {
    private(set) var managers: [NETunnelProviderManager] = []
    /// Bumped on every VPN status change so views re-read `connection.status`.
    private(set) var statusTick = 0
    var lastError: String?

    /// Set with the `-TVGuardDemo` launch argument: fake profiles for App Store screenshots.
    let demoProfiles: [DemoProfile]? = ProcessInfo.processInfo.arguments.contains("-TVGuardDemo") ? DemoProfile.samples : nil

    private var observer: NSObjectProtocol?

    init() {
        observer = NotificationCenter.default.addObserver(
            forName: .NEVPNStatusDidChange, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.statusTick += 1 }
        }
        Task { await reload() }
    }

    func reload() async {
        do {
            let all = try await NETunnelProviderManager.loadAllFromPreferences()
            managers = all.sorted { ($0.localizedDescription ?? "") < ($1.localizedDescription ?? "") }
        } catch {
            lastError = error.localizedDescription
        }
    }

    /// Saves an imported file as a new VPN profile. The system asks the user to allow it the first time.
    func add(_ config: ImportedConfig) async throws {
        let manager = NETunnelProviderManager()
        manager.localizedDescription = uniqueName(config.name)
        let proto = try NETunnelProviderProtocol(imported: config, serverAddress: config.serverDescription)
        manager.protocolConfiguration = proto
        manager.isEnabled = true
        do {
            try await manager.saveToPreferences()
        } catch {
            proto.deleteStoredConfig()
            throw error
        }
        await reload()
    }

    func remove(_ manager: NETunnelProviderManager) async {
        manager.connection.stopVPNTunnel()
        do {
            try await manager.removeFromPreferences()
            (manager.protocolConfiguration as? NETunnelProviderProtocol)?.deleteStoredConfig()
        } catch {
            lastError = error.localizedDescription
        }
        await reload()
    }

    /// Connects `manager`, or disconnects it if it is already up.
    func toggle(_ manager: NETunnelProviderManager) async {
        let status = manager.connection.status
        if status == .connected || status == .connecting || status == .reasserting {
            manager.connection.stopVPNTunnel()
            return
        }
        do {
            // Only one profile can be the active VPN configuration at a time.
            if !manager.isEnabled {
                manager.isEnabled = true
                try await manager.saveToPreferences()
                try await manager.loadFromPreferences()
            }
            try manager.connection.startVPNTunnel()
        } catch {
            lastError = error.localizedDescription
        }
    }

    private func uniqueName(_ base: String) -> String {
        let existing = Set(managers.compactMap(\.localizedDescription))
        guard existing.contains(base) else { return base }
        var index = 2
        while existing.contains("\(base) \(index)") { index += 1 }
        return "\(base) \(index)"
    }
}

struct DemoProfile: Identifiable {
    let id = UUID()
    let name: String
    let server: String
    let status: NEVPNStatus

    static let samples = [
        DemoProfile(name: "Home", server: "vpn.example.net:51820", status: .connected),
        DemoProfile(name: "Paris", server: "fr-par.example.com:51820", status: .disconnected),
        DemoProfile(name: "New York", server: "us-nyc.example.com:51820", status: .disconnected),
        DemoProfile(name: "Tokyo", server: "jp-tyo.example.com:51820", status: .disconnected),
    ]
}

extension NEVPNStatus {
    var label: String {
        switch self {
        case .connected: return String(localized: "Connected")
        case .connecting: return String(localized: "Connecting…")
        case .disconnecting: return String(localized: "Disconnecting…")
        case .reasserting: return String(localized: "Reconnecting…")
        case .disconnected: return String(localized: "Disconnected")
        case .invalid: return String(localized: "Invalid")
        @unknown default: return String(localized: "Unknown")
        }
    }

    var isActive: Bool { self == .connected || self == .connecting || self == .reasserting }
}
