# FanPilot

FanPilot is a native macOS fan control and thermal management app for Apple Silicon Macs.

It combines a menu bar controller, a desktop control console, runtime hardware detection, and a daemon-backed native control path with explicit safety fallback behavior.

## Highlights

- Native macOS app with menu bar access and a full control window
- Localized UI in `Chinese / English / Japanese`
- Runtime machine detection with `verifiedNative / monitorOnly / unsupported`
- Live telemetry for temperature, RPM, and thermal pressure
- Clear separation between preview, monitor-only, and real native fan writes
- Safer Apple Silicon control flow backed by a daemon and audit trail

## Repository Layout

- `apps/FanPilotApp`: macOS app, settings workspace, menu bar UI
- `apps/FanPilotDaemon`: daemon, control loop, runtime bridge
- `packages/CoreKit`: domain models, config, policy types
- `packages/HardwareKit`: machine detection, bridge, sensor and fan control
- `packages/IPCBridge`: XPC protocol and client wiring
- `packages/DesignSystem`: theme tokens and shared SwiftUI components
- `packages/SupportKit`: localization, presentation, config storage, logging, mock data
- `docs`: setup and architecture notes

## Getting Started

### Generate the project

```bash
make project
```

### Build locally

```bash
make build-app
make build-daemon
make test
```

### Signed local install

Use your own Apple Development signing identity and Team ID:

```bash
make signing-identities
make signing-team
DEVELOPMENT_TEAM=<YOUR_TEAM_ID> make install-local
```

### Development packaging

```bash
DEVELOPMENT_TEAM=<YOUR_TEAM_ID> make archive-app-dev
DEVELOPMENT_TEAM=<YOUR_TEAM_ID> make package-dmg-dev
DEVELOPMENT_TEAM=<YOUR_TEAM_ID> make verify-package-dev
```

## Runtime Model

- `verifiedNative`: native fan writes are allowed when the privileged daemon is available
- `monitorOnly`: monitoring is available, native writes stay blocked
- `unsupported`: the app stays in safe monitoring mode with explicit status

FanPilot does not treat unknown Apple Silicon hardware as writable by default.

## Open Source Notes

- This repository is published with a clean public history
- Local signing and daemon installation instructions use placeholders only
- Developer ID notarization and external distribution are not part of this repository's default workflow yet

## License

MIT. See [LICENSE](LICENSE).
