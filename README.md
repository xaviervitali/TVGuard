# TVGuard

A minimal, open-source VPN client for Apple TV (tvOS 17+). Bring your own WireGuard® server: send a `.conf` file from your phone and connect with one click of the remote.

<p>
  <img src="docs/screenshots/en-1-profiles.jpg" width="49%" alt="Profile list">
  <img src="docs/screenshots/en-2-import.jpg" width="49%" alt="Import screen">
</p>

- **Easy import**: open "Add a profile", scan the QR code with your phone, pick or paste your `.conf`. No typing with the remote.
- **Simple**: one list, one click to connect or disconnect.
- **Private**: no account, no analytics. Configs and private keys stay on the Apple TV, in the Keychain. TVGuard provides no servers.
- English and French.

WireGuard (`.conf`) only for now. OpenVPN (`.ovpn`) files are recognised and refused with a clear message.

> TVGuard is not on the App Store: Apple only accepts VPN apps from organization developer accounts. You can build and install it yourself.

## Install on your Apple TV

You need a Mac with Xcode and a **paid** Apple Developer account (Network Extensions are not available with a free account). The app runs on a real Apple TV only, not in the Simulator.

1. Install the tools:
   - [Go](https://go.dev/dl/) (in `~/sdk/go`, `/usr/local/go` or via Homebrew), used to build wireguard-go.
   - [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).
2. Clone and configure:
   ```bash
   git clone https://github.com/xaviervitali/TVGuard.git
   cd TVGuard
   ```
   In `project.yml`, set `DEVELOPMENT_TEAM` to your Team ID and `BASE_BUNDLE_ID` to an identifier of your own (e.g. `com.yourname.TVGuard`).
3. Generate and open the project:
   ```bash
   xcodegen generate
   open TVGuard.xcodeproj
   ```
4. Pair your Apple TV with Xcode (Apple TV: Settings > Remotes and Devices > Remote App and Devices; Xcode: Window > Devices and Simulators), select it as the run destination and press Run.

Apps installed this way stay valid for one year with a paid account; run them again from Xcode to renew.

## Using it

1. On the TV, open TVGuard and select **Add a profile**.
2. Scan the QR code with your phone (same Wi-Fi network), or open the address shown in a browser.
3. Pick your WireGuard `.conf` file (or paste it) and press **Send to Apple TV**.
4. Accept the VPN configuration prompt, then select the profile to connect.

## How it works

- `App/` – SwiftUI app: profile list, connect/disconnect, import screen (QR code + local web page on port 8080, running only while the screen is open).
- `Extension/` – Packet Tunnel provider using WireGuardKit.
- `Shared/` – config detection/validation, wg-quick parser (from wireguard-apple), Keychain storage.
- `Vendor/wireguard-apple/` – WireGuardKit, patched for tvOS: `.tvOS(.v17)` platform, `os(tvOS)` branches, tvOS GOOS mapping in the Go Makefile, updated wireguard-go dependencies, `<sys/types.h>` include.

Profiles are `NETunnelProviderManager`s. The config text (with private keys) is stored in the Keychain, shared by the app and the extension through `keychain-access-groups`; the profile keeps a persistent reference in `passwordReference` and the protocol kind in `providerConfiguration`. An OpenVPN engine could be added by switching on that kind in `PacketTunnelProvider`.

Strings are in `Shared/Localizable.xcstrings` and `App/InfoPlist.xcstrings`; the import web page picks French from the browser language. `Tools/make_icon.py` generates the icon layers, `Tools/screenshots.sh` captures demo-mode screenshots (`-TVGuardDemo`, `-TVGuardDemoImport`). `docs/APP_STORE.md` holds the App Store metadata prepared for a future release.

## License

MIT, see [LICENSE](LICENSE). Includes [wireguard-apple](https://git.zx2c4.com/wireguard-apple/) (MIT) and [wireguard-go](https://git.zx2c4.com/wireguard-go/) (MIT).

WireGuard is a registered trademark of Jason A. Donenfeld. TVGuard is not affiliated with or endorsed by the WireGuard project.
