# AGENTS.md

This file is the Codex/project onboarding entrypoint for the public FanPilot repository.

## Product Goal

FanPilot is a native Apple Silicon thermal control app for macOS.

Core expectations:

- Native macOS experience with menu bar access and a full control window
- Localized UI in Chinese, English, and Japanese
- Runtime machine detection with safe fallback behavior
- No native fan writes unless runtime privilege and hardware support are both verified

## Module Boundaries

- `apps/FanPilotApp`: app UI and user interaction
- `apps/FanPilotDaemon`: daemon and control loop
- `packages/CoreKit`: domain models and config
- `packages/HardwareKit`: hardware runtime and fan control
- `packages/IPCBridge`: XPC boundary
- `packages/DesignSystem`: theme and shared components
- `packages/SupportKit`: localization, presentation, logging, config storage

## Core Rules

- Native writes only happen when hardware support and daemon privilege are both verified
- Unknown Apple Silicon hardware must fail safe
- User-facing strings belong in localization/presentation layers, not in domain models
- Public docs and examples must stay sanitized and use placeholders for local signing data

## Common Commands

```bash
make project
make test
make build-app
make build-daemon
make signing-identities
make signing-team
DEVELOPMENT_TEAM=<YOUR_TEAM_ID> make install-local
DEVELOPMENT_TEAM=<YOUR_TEAM_ID> make install-dev-daemon
DEVELOPMENT_TEAM=<YOUR_TEAM_ID> make archive-app-dev
DEVELOPMENT_TEAM=<YOUR_TEAM_ID> make package-dmg-dev
DEVELOPMENT_TEAM=<YOUR_TEAM_ID> make verify-package-dev
DEVELOPMENT_TEAM=<YOUR_TEAM_ID> make package-dev
```

## Pre-Commit Checks

- Run `swift build` or `swift test` for the packages touched by your change
- If packaging or project generation changed, also validate the Xcode project build
- Keep README and setup docs aligned with the current product behavior

## Git Workflow

- Use feature branches for implementation work
- Do not rewrite published history without an explicit reason
- Keep commits user-value oriented and easy to review
