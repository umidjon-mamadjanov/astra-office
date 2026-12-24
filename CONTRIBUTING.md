# Contributing to Astra Office

Thank you for considering a contribution.

## Before you start

- Read [README.md](README.md), [the specification](docs/SPECIFICATION.md), and [the architecture](docs/ARCHITECTURE.md).
- Check existing issues and pull requests before starting substantial work.
- For a large feature or architecture change, open an issue first to discuss scope.

## Development principles

- Keep domain logic independent from Flutter widgets and provider SDKs.
- Prefer small, focused pull requests.
- Add or update tests for behavior changes.
- Do not commit API keys, tokens, personal data, generated secrets, or local database files.
- Treat model output as untrusted input.
- Do not add unrestricted shell execution or bypass approval requirements.
- Document new provider integrations and platform-specific behavior.

## Development environment

The repository contains a minimal Flutter application scaffold. Install a Flutter SDK compatible with the version used by the CI workflow, then run commands from the repository root.

Check the installed toolchain:

```bash
flutter --version
dart --version
```

Install dependencies and run the project checks:

```bash
flutter pub get
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test
```

To apply formatting locally before checking it, run `dart format .`.

If Flutter is unavailable in your environment, do not claim that local Flutter checks passed. You can still review documentation and contribute changes, but the GitHub Actions workflow must pass before a code change is considered validated.

## Pull requests

A pull request should include:
- A concise description of the problem and solution.
- Linked issue, if one exists.
- Screenshots or a short recording for UI changes.
- Tests and manual verification performed.
- Platform(s) tested.
- Any migration, permission, privacy, or security impact.

Keep unrelated formatting and refactoring out of feature pull requests. Do not claim a platform is supported based only on a successful formatting, analysis, or widget-test workflow; report the exact platforms on which builds and smoke tests were performed.

## Reporting security issues

Do not publish credentials, exploitable details, or private user data in public issues. Follow [SECURITY.md](SECURITY.md) for responsible reporting.

## License

By contributing, you agree that your contributions are submitted under the repository's Apache License 2.0, subject to applicable contributor rights.
