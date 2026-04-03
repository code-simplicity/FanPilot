# Contributing to FanPilot

## Development Flow

1. Create a feature branch from `main`
2. Make focused changes
3. Run the relevant build or test commands
4. Update docs if behavior or setup changed
5. Open a pull request with a clear summary and validation notes

## Expectations

- Keep Apple Silicon safety behavior explicit
- Do not introduce native fan writes for unsupported hardware
- Route user-facing strings through localization resources
- Prefer small, reviewable changes over large mixed refactors
