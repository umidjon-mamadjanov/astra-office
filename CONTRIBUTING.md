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

## Code quality

Before submitting a pull request, run the checks available in the project:

```bash
dart format .
flutter analyze
flutter test
```

These commands become fully applicable after the Flutter scaffold is added. If a command cannot run in your environment, state that clearly in the pull request.

## Pull requests

A pull request should include:
- A concise description of the problem and solution.
- Linked issue, if one exists.
- Screenshots or a short recording for UI changes.
- Tests and manual verification performed.
- Platform(s) tested.
- Any migration, permission, privacy, or security impact.

Keep unrelated formatting and refactoring out of feature pull requests.

## Reporting security issues

Do not publish credentials, exploitable details, or private user data in public issues. Follow [SECURITY.md](SECURITY.md) for responsible reporting.

## License

By contributing, you agree that your contributions are submitted under the repository's Apache License 2.0, subject to applicable contributor rights.
