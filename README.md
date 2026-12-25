# Astra Office

**Your AI-powered virtual company.**

Astra Office is an open-source, cross-platform application for building and managing a customizable virtual company staffed by multiple AI agents. Users create departments, configure agents, connect their own AI APIs, assign projects, and observe collaborative work in a 2D pixel-art office.

> **Project status:** Foundation stage. The repository now contains product and architecture documentation, a minimal Flutter application shell, a widget smoke test, and GitHub Actions checks. Core product features—including persistence, provider integrations, and the multi-agent runtime—are not implemented yet.

## Product principles

- **Cross-platform:** one shared Flutter/Dart application for Android, iOS, Windows, Linux, and macOS.
- **Bring Your Own API (BYOK):** users add and manage their own AI provider connections, API keys, endpoints, and model identifiers.
- **Multi-agent by design:** agents have distinct roles and collaborate through task delegation, handoffs, shared project context, review, and execution events.
- **Local-first:** company data and orchestration state are stored on the user's device by default.
- **Provider-agnostic:** the product uses a common provider contract and adapters; it is not tied to one AI vendor.
- **No mandatory Astra server:** the MVP does not require infrastructure operated or paid for by Astra.

## Cross-platform approach

Astra Office is one Flutter application, not five separately maintained products. Shared Dart modules own domain rules, orchestration, agent management, provider contracts, persistence abstractions, and most UI behavior.

Platform-specific capabilities—secure credential storage, file access, notifications, lifecycle handling, window behavior, packaging, and signing—are isolated behind adapters. The UI adapts to compact phone, medium tablet, and expanded desktop layouts. Platform support is only claimed after build and smoke-test validation on that target.

## User-managed AI providers

Users add their own provider configurations. A configuration can include a provider type, display name, API key, optional base URL, model identifier, and supported request options. Credentials are stored using the platform's secure storage facility where available; they are never committed to source control or sent to Astra servers.

The first provider implementation should support a well-defined OpenAI-compatible API format with a custom base URL and model ID. Additional providers with incompatible APIs require dedicated adapters. The app must not claim that an arbitrary URL or API is supported merely because a user can enter it.

Users can assign different configured models to different agents. API usage and billing remain with the provider account chosen by the user.

## Multi-agent behavior

A user can create a team with a coordinator and specialist agents. The orchestration engine turns an approved goal into tasks, assigns tasks to agents, tracks dependencies, passes bounded context, records handoffs, and combines outputs. Independent tasks may run concurrently within user-configured limits. Agents do not gain unrestricted access to tools or external services.

## Planned technology

| Area | Planned choice |
|---|---|
| Application and UI | Flutter / Dart |
| 2D office | Flutter CustomPainter; evaluate Flame for sprite-heavy scenes |
| State management | Riverpod |
| Navigation | GoRouter |
| Local database | SQLite with Drift |
| Networking | Dio and provider-specific streaming adapters |
| Secure local secrets | OS-backed secure storage, validated per platform |
| Platform features | Flutter plugins and narrow native adapters |
| Tests | Dart unit/widget tests and Flutter integration tests |
| CI | GitHub Actions with platform-specific runners |

## Target platforms

- Android
- iOS
- Windows
- Linux
- macOS

Web is not part of the initial platform commitment. iOS builds require Apple's toolchain on macOS. Background execution on mobile is constrained by the operating system; uninterrupted autonomous work is not guaranteed while the app is suspended.

## Documentation

- [Product and technical specification](docs/SPECIFICATION.md)
- [Architecture](docs/ARCHITECTURE.md)
- [Roadmap](docs/ROADMAP.md)
- [Contributing](CONTRIBUTING.md)

## Development status

The current app is only a minimal Flutter shell with a welcome screen. The repository has a widget smoke test and a GitHub Actions workflow that checks Dart formatting, static analysis, and tests. These checks do not establish that installable builds have been validated on Android, iOS, Windows, Linux, or macOS.

Local persistence, company and agent management, provider connections, secure credential storage, the multi-agent runtime, and the pixel-art office are planned work. No feature-complete or installable release is available yet. See the [roadmap](docs/ROADMAP.md) for implementation milestones.

## Contributing

Read [CONTRIBUTING.md](CONTRIBUTING.md) before opening a pull request.

## License

Astra Office is intended to be distributed under the Apache License 2.0. See [LICENSE](LICENSE).
