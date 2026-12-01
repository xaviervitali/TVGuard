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
        manager.protocolConfiguration = NETunnelProviderProtocol(imported: config, serverAddress: config.serverDescription)
        manager.isEnabled = true
        try await manager.saveToPreferences()
        await reload()
    }

    func remove(_ manager: NETunnelProviderManager) async {
        manager.connection.stopVPNTunnel()
        do {
            try await manager.removeFromPreferences()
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

extension NEVPNStatus {
    var label: String {
        switch self {
        case .connected: return "Connected"
        case .connecting: return "Connecting…"
        case .disconnecting: return "Disconnecting…"
        case .reasserting: return "Reconnecting…"
        case .disconnected: return "Disconnected"
        case .invalid: return "Invalid"
        @unknown default: return "Unknown"
        }
    }

    var isActive: Bool { self == .connected || self == .connecting || self == .reasserting }
}
