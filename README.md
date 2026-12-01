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

Profiles are stored by the system as `NETunnelProviderManager`s. The config text (with private keys) lives in the Keychain, shared by the app and the extension through `keychain-access-groups`; the profile keeps a persistent reference in `passwordReference` and the protocol `kind` in `providerConfiguration`. An OpenVPN engine can be added later by switching on `kind` in `PacketTunnelProvider`. Profiles created before the Keychain change keep working (legacy `config` key).

## Localization

English (development language) and French, in `Shared/Localizable.xcstrings` and `App/InfoPlist.xcstrings`. The import web page picks French from the browser language.

## App Store

See `docs/APP_STORE.md` (checklist, metadata, review notes), `docs/privacy.html` (privacy policy to host) and `Tools/screenshots.sh` (demo-mode screenshots from a real Apple TV: launch arguments `-TVGuardDemo` and `-TVGuardDemoImport`).
