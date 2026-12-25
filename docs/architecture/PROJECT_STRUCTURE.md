# Astra Office — Project Structure

The codebase is a **feature-first modular monolith**. Features own their domain, data, and presentation code. Shared infrastructure stays outside feature folders only when it is genuinely reused.

## Current structure

```text
lib/
├── app/
│   ├── app_shell.dart
│   └── astra_office_app.dart
├── core/
│   ├── database/
│   │   └── astra_database.dart
│   ├── design_system/
│   │   ├── app_breakpoints.dart
│   │   └── app_theme.dart
│   └── security/
│       ├── flutter_secure_secret_store.dart
│       └── secret_store.dart
├── features/
│   ├── agents/
│   │   ├── data/
│   │   ├── domain/
│   │   └── presentation/
│   ├── company/
│   │   ├── data/
│   │   └── domain/
│   ├── office/
│   │   └── presentation/
│   ├── projects/
│   │   ├── data/
│   │   └── domain/
│   ├── settings/
│   │   ├── data/
│   │   │   ├── openai_compatible_client.dart
│   │   │   └── provider_connection_repository.dart
│   │   ├── domain/
│   │   │   └── provider_connection.dart
│   │   └── presentation/
│   │       └── settings_page.dart
│   └── tasks/
│       ├── data/
│       ├── domain/
│       └── presentation/
└── main.dart
```

## Feature growth convention

When a feature needs more business logic, add an application layer locally:

```text
features/<feature>/
├── domain/          # Framework-independent entities, policies, contracts
├── application/     # Use cases and feature-level orchestration
├── data/            # Repository implementations and data mapping
└── presentation/    # Screens, widgets, and view models
```

Do not create empty layers or placeholder abstractions in advance. Introduce a layer when it has a real responsibility and tests.

## Current implementation boundaries

- Company, agent, project, and task records are persisted locally in SQLite through Drift's database executor and feature-owned repositories.
- Provider connections and model profiles are persisted in SQLite. The API key itself is stored through the `SecretStore` abstraction using `flutter_secure_storage`; SQLite stores only an opaque secret reference.
- Settings supports creating, listing, testing, and deleting an OpenAI-compatible provider connection. The test action sends a small chat-completion request only when the user explicitly selects Test connection.
- The current AI adapter implements the non-streaming OpenAI-compatible `chat/completions` request/response shape. It does not claim compatibility with every provider API, and it does not yet implement model discovery, streaming, tool calls, or automatic retries.
- Provider URL validation requires HTTPS and rejects embedded credentials, query strings, and fragments. Normal TLS certificate validation is retained.
- API secrets must never be written to SQLite, logs, ordinary exports, or source control. Client-side secure storage reduces exposure at rest but cannot protect a compromised device from all extraction.
- The current persistence implementation uses explicit SQL statements inside the database/data boundary. UI code must not issue SQL or depend on table names.
- Agents can be assigned a provider model profile. The task execution service runs one explicitly assigned task through that agent's configured model and persists the run, result/error message, and task state. Successful output enters `needs_review`; a person must explicitly mark it completed before the coordinator advances.
- The project coordinator selects one ready assigned task per invocation, prioritizes urgent/high/normal/low work, records handoff and result events, and pauses for human review after each AI result. It is intentionally sequential: no automatic multi-agent parallelism, retries, cancellation, or arbitrary tool execution.
- Task dependencies are stored as directed prerequisite edges. The repository rejects cross-project edges, self-dependencies, and cycles; the coordinator will not delegate a task until every prerequisite is completed. The initial coordinator caps each project workflow at five assigned tasks.

## Dependency direction

- `app/` composes the application and connects top-level navigation.
- `features/*/presentation` may invoke feature application services for user-triggered workflows; it must not issue SQL or construct provider HTTP requests.
- `features/*/domain` must not import Flutter, plugins, or infrastructure packages.
- `core/` contains small, stable primitives shared by multiple features. It must not become a dumping ground for feature-specific code.
- Platform integrations are placed behind narrow interfaces.
- Feature modules must not import another feature's private implementation. Cross-feature communication goes through explicit application contracts or shared domain types.

## Responsive layout baseline

- Compact: width up to 599 logical pixels; bottom navigation.
- Medium: 600–839 logical pixels; navigation rail with labels.
- Expanded: 840 logical pixels and above; extended navigation rail.

These are initial design thresholds, not device classifications. Layouts respond to available window width.

## Deliberately deferred

- Model discovery, streaming completions, structured tool calls, and provider-specific adapters.
- Default/override routing policies, provider/model management beyond the initial connection profile, and usage budgets.
- Automatic task planning, dynamic delegation, parallel agent execution, cancellation, persisted run recovery, and richer approval workflows.
- Pixel-art office rendering and accessible activity/timeline views.
- Native platform integration validation on physical devices and all supported desktop operating systems.
