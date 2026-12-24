# Astra Office

**Your AI-powered virtual company.**

Astra Office is an open-source, cross-platform application for creating and managing a customizable virtual company staffed by AI agents. Users can create departments, configure AI employees, assign projects and tasks, and observe work through a 2D pixel-art office.

> **Project status:** Early planning / foundation. The repository currently contains project documentation; the application implementation has not started.

## Product goals

- Create a personal virtual company with configurable AI employees.
- Coordinate agents through explicit tasks, handoffs, and review steps.
- Visualize agent activity in a 2D pixel-art office.
- Let users connect their own cloud AI provider accounts (BYOK).
- Keep company data local by default; no Astra-hosted server is required for the MVP.
- Support Android, iOS, Windows, Linux, and macOS from a shared Flutter codebase.

## Planned technology

| Area | Planned choice |
|---|---|
| Application and UI | Flutter / Dart |
| 2D office | Flutter CustomPainter; evaluate Flame for sprite-heavy scenes |
| State management | Riverpod |
| Navigation | GoRouter |
| Local database | SQLite with Drift |
| Networking | Dio; streaming adapter where supported |
| Secure local secrets | OS-backed secure storage |
| Tests | Dart unit/widget tests and Flutter integration tests |
| CI | GitHub Actions |

These are initial decisions and may be revised through documented architecture decision records.

## Architecture at a glance

The MVP is a **local-first client**. The Flutter application owns the user interface, local company data, task state, and orchestration flow. AI inference is performed by a cloud provider selected and configured by the user. Provider credentials are user-owned and must never be committed to the repository.

The MVP does not require a central Astra Office server. Optional synchronization, collaboration, and hosted services are out of scope until separately designed.

## Target platforms

- Android
- iOS
- Windows
- Linux
- macOS

Platform support depends on the current Flutter support matrix and the availability of the relevant build environment. In particular, iOS builds require Apple's toolchain on macOS.

## Documentation

- [Product and technical specification](docs/SPECIFICATION.md)
- [Architecture](docs/ARCHITECTURE.md)
- [Roadmap](docs/ROADMAP.md)
- [Contributing](CONTRIBUTING.md)

## Development status

The first milestone is documentation and project scaffolding. No installable application or working AI agent runtime is available yet.

## Contributing

Read [CONTRIBUTING.md](CONTRIBUTING.md) before opening a pull request. Feature proposals and bug reports should include reproducible details and expected behavior.

## License

Astra Office is intended to be distributed under the Apache License 2.0. See [LICENSE](LICENSE).
