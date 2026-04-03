# FanPilot Setup

## Local Development

1. Run `make project`.
2. Open `FanPilot.xcworkspace` in Xcode.
3. Configure signing for the app and daemon targets with the same Apple Development team.
4. Confirm available signing identities:

   ```bash
   make signing-identities
   make signing-team
   ```

5. Install a signed local build:

   ```bash
   DEVELOPMENT_TEAM=<YOUR_TEAM_ID> make install-local
   ```

6. Launch the installed app and use the main control workspace to connect the normal runtime environment.
7. If macOS requires approval, complete approval in System Settings and then reopen FanPilot.

## Development Commands

```bash
make build-app
make build-daemon
make test
make daemon-dev-status
make uninstall-dev-daemon
DEVELOPMENT_TEAM=<YOUR_TEAM_ID> make install-local
DEVELOPMENT_TEAM=<YOUR_TEAM_ID> make install-dev-daemon
DEVELOPMENT_TEAM=<YOUR_TEAM_ID> make archive-app-dev
DEVELOPMENT_TEAM=<YOUR_TEAM_ID> make package-dmg-dev
DEVELOPMENT_TEAM=<YOUR_TEAM_ID> make verify-package-dev
DEVELOPMENT_TEAM=<YOUR_TEAM_ID> make package-dev
```

## Packaging Notes

- The development DMG flow is meant for local validation and internal sharing
- Production notarization is not included yet
- `install-dev-daemon` is a development helper path, not the default end-user install path

## Environment Notes

- Some sandboxed environments may block parts of `swift test`
- The generated Xcode project should build with `xcodebuild -project FanPilot.xcodeproj`
- Build artifacts are written to `dist/dev/<version>/` for development packaging
