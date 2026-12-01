import NetworkExtension
import SwiftUI

struct ContentView: View {
    @Environment(TunnelsModel.self) private var model
    @State private var showingImport = false
    @State private var pendingDelete: NETunnelProviderManager?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(model.managers, id: \.self) { manager in
                        ProfileRow(manager: manager, tick: model.statusTick) {
                            Task { await model.toggle(manager) }
                        }
                        .contextMenu {
                            Button("Delete", role: .destructive) { pendingDelete = manager }
                        }
                    }
                } footer: {
                    if !model.managers.isEmpty {
                        Text("Select a profile to connect or disconnect. Press and hold to delete it.")
                    }
                }

                Section {
                    Button {
                        showingImport = true
                    } label: {
                        Label("Add a profile", systemImage: "plus.circle")
                    }
                }
            }
            .overlay {
                if model.managers.isEmpty {
                    ContentUnavailableView(
                        "No VPN profile",
                        systemImage: "lock.shield",
                        description: Text("Add a WireGuard .conf file from your phone or computer.")
                    )
                    .allowsHitTesting(false)
                }
            }
            .navigationTitle("TVGuard")
        }
        .sheet(isPresented: $showingImport) {
            ImportView()
        }
        .confirmationDialog(
            "Delete \(pendingDelete?.localizedDescription ?? "this profile")?",
            isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                if let manager = pendingDelete { Task { await model.remove(manager) } }
                pendingDelete = nil
            }
        }
        .alert(
            "Error",
            isPresented: Binding(get: { model.lastError != nil }, set: { if !$0 { model.lastError = nil } })
        ) {
            Button("OK") { model.lastError = nil }
        } message: {
            Text(model.lastError ?? "")
        }
    }
}

private struct ProfileRow: View {
    let manager: NETunnelProviderManager
    let tick: Int
    let action: () -> Void

    var body: some View {
        let status = manager.connection.status
        Button(action: action) {
            HStack(spacing: 24) {
                Image(systemName: status == .connected ? "lock.shield.fill" : "lock.shield")
                    .foregroundStyle(status == .connected ? .green : .secondary)
                    .font(.title2)
                VStack(alignment: .leading, spacing: 4) {
                    Text(manager.localizedDescription ?? "VPN")
                    Text(manager.protocolConfiguration?.serverAddress ?? "")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text(status.label)
                    .font(.callout)
                    .foregroundStyle(status == .connected ? .green : .secondary)
            }
        }
        .id(tick)
    }
}
