import NetworkExtension
import SwiftUI

struct ContentView: View {
    @Environment(TunnelsModel.self) private var model
    @State private var showingImport = false
    @State private var pendingDelete: NETunnelProviderManager?

    private var isEmpty: Bool { model.demoProfiles == nil && model.managers.isEmpty }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if let demo = model.demoProfiles {
                        ForEach(demo) { profile in
                            ProfileRow(name: profile.name, server: profile.server, status: profile.status) {}
                        }
                    } else {
                        ForEach(model.managers, id: \.self) { manager in
                            ProfileRow(
                                name: manager.localizedDescription ?? "VPN",
                                server: manager.protocolConfiguration?.serverAddress ?? "",
                                status: manager.connection.status
                            ) {
                                Task { await model.toggle(manager) }
                            }
                            .id("\(ObjectIdentifier(manager))-\(model.statusTick)")
                            .contextMenu {
                                Button("Delete", role: .destructive) { pendingDelete = manager }
                            }
                        }
                    }
                } footer: {
                    if !isEmpty {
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
                if isEmpty {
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
        .onAppear {
            if ProcessInfo.processInfo.arguments.contains("-TVGuardDemoImport") { showingImport = true }
        }
        .sheet(isPresented: $showingImport) {
            ImportView()
        }
        .confirmationDialog(
            "Delete \(pendingDelete?.localizedDescription ?? String(localized: "this profile"))?",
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
    let name: String
    let server: String
    let status: NEVPNStatus
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ProfileRowLabel(name: name, server: server, status: status)
        }
    }
}

/// Row content; reads focus so the "connected" green stays readable on the white focus background.
private struct ProfileRowLabel: View {
    let name: String
    let server: String
    let status: NEVPNStatus
    @Environment(\.isFocused) private var isFocused

    private var accent: Color {
        isFocused ? Color(red: 0.05, green: 0.55, blue: 0.25) : .green
    }

    var body: some View {
        HStack(spacing: 24) {
            Image(systemName: status == .connected ? "lock.shield.fill" : "lock.shield")
                .foregroundStyle(status == .connected ? accent : .secondary)
                .font(.title2)
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: name)
                Text(verbatim: server)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(verbatim: status.label)
                .font(.callout)
                .foregroundStyle(status == .connected ? accent : .secondary)
        }
    }
}
