import CoreImage.CIFilterBuiltins
import SwiftUI

/// Shows a QR code and URL. The user opens it on a phone or computer on the same
/// network and sends `.conf` files, which are added as VPN profiles.
struct ImportView: View {
    @Environment(TunnelsModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var server = ImportServer()
    @State private var url: String?
    @State private var startError: String?
    @State private var received: [String] = []

    var body: some View {
        VStack(spacing: 40) {
            Text("Add a VPN profile")
                .font(.title2)

            if let url {
                HStack(alignment: .center, spacing: 60) {
                    if let qr = Self.qrImage(for: url) {
                        Image(uiImage: qr)
                            .interpolation(.none)
                            .resizable()
                            .frame(width: 320, height: 320)
                            .padding(20)
                            .background(.white, in: RoundedRectangle(cornerRadius: 20))
                    }
                    VStack(alignment: .leading, spacing: 20) {
                        Text("1. Scan the code with your phone, or open this address in a browser on the same network:")
                        Text(verbatim: url)
                            .font(.title3.monospaced())
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                            .foregroundStyle(.tint)
                        Text("2. Pick your WireGuard .conf file and press Send.")
                        Text("Keep this screen open until the file arrives.")
                            .foregroundStyle(.secondary)
                    }
                    .font(.callout)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(width: 620, alignment: .leading)
                }
            } else if let startError {
                Text(verbatim: startError).foregroundStyle(.red)
            } else {
                ProgressView()
            }

            if !received.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(received, id: \.self) { Text(verbatim: $0) }
                }
                .font(.callout)
            }

            Button("Done") { dismiss() }
        }
        .padding(60)
        .task { start() }
        .onDisappear { server.stop() }
    }

    private func start() {
        server.onFile = { name, text in
            do {
                let config = try ImportedConfig(fileName: name, text: text)
                try await model.add(config)
                received.append(String(localized: "✓ \(config.name) added"))
                return nil
            } catch {
                let message = error.localizedDescription
                received.append("✗ \(name): \(message)")
                return message
            }
        }
        do {
            try server.start()
            guard let ip = LocalAddress.ipv4() else {
                startError = String(localized: "The Apple TV is not connected to a local network.")
                return
            }
            url = model.demoProfiles != nil ? "http://192.168.1.42:8080" : "http://\(ip):\(server.port)"
        } catch {
            startError = String(localized: "Could not start the import page: \(error.localizedDescription)")
        }
    }

    private static func qrImage(for string: String) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(string.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 12, y: 12)),
              let cgImage = CIContext().createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: cgImage)
    }
}
