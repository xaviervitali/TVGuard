# TVGuard

Minimal VPN client for Apple TV (tvOS 17+). V1: WireGuard (`.conf`) only; `.ovpn` files are recognised and refused with a clear message.

## Build

Requirements: Xcode, Go installed in `~/sdk/go` (used by `Vendor/wireguard-apple/Sources/WireGuardKitGo/Makefile`), XcodeGen.

```bash
xcodegen generate
open TVGuard.xcodeproj
```

Run on a real Apple TV (Network Extensions don't run in the Simulator).

## Layout

- `App/` – SwiftUI app: profile list, connect/disconnect, import screen (QR code + local web page on port 8080).
- `Extension/` – Packet Tunnel provider (WireGuardKit).
- `Shared/` – config detection/validation, wg-quick parser (from wireguard-apple, MIT).
- `Vendor/wireguard-apple/` – WireGuardKit (MIT), patched for tvOS: `.tvOS(.v17)` platform, `os(tvOS)` branches, tvOS GOOS mapping in the Go Makefile, updated wireguard-go deps, `<sys/types.h>` include.

Profiles are stored by the system as `NETunnelProviderManager`s; the config text lives in `providerConfiguration` (`kind` + `config`), so an OpenVPN engine can be added later by switching on `kind` in `PacketTunnelProvider`.
