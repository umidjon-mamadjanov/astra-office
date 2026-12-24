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
│   └── design_system/
│       ├── app_breakpoints.dart
│       └── app_theme.dart
├── features/
│   ├── agents/
│   │   ├── data/
│   │   │   └── local_agent_repository.dart
│   │   ├── domain/
│   │   │   └── agent.dart
│   │   └── presentation/
│   │       └── agents_page.dart
│   ├── company/
│   │   ├── data/
│   │   │   └── local_company_repository.dart
│   │   └── domain/
│   │       └── company.dart
│   ├── office/
│   │   └── presentation/
│   │       └── office_page.dart
│   ├── projects/
│   │   ├── data/
│   │   │   └── local_project_repository.dart
│   │   └── domain/
│   │       └── project.dart
│   ├── settings/
│   │   └── presentation/
│   │       └── settings_page.dart
│   └── tasks/
│       ├── data/
│       │   └── local_task_repository.dart
│       ├── domain/
│       │   └── task.dart
│       └── presentation/
│           └── tasks_page.dart
└── main.dart

test/
├── app/
│   └── app_shell_test.dart
└── core/
    └── database/
        └── astra_database_test.dart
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
- The current database schema also contains foundational tables for provider connections, model profiles, task dependencies, execution runs, agent messages, and approvals. These tables are schema groundwork only; they do **not** mean provider networking, secure credential storage, scheduling, or multi-agent execution is implemented.
- Settings currently contains a placeholder screen. Provider configuration and credential management are not yet available in the UI.
- API secrets must never be written to SQLite, logs, ordinary exports, or source control. The planned implementation stores secrets through a platform secure-storage adapter and persists only opaque secret references.
- The current persistence implementation uses explicit SQL statements inside the database/data boundary. UI code must not issue SQL or depend on table names.
- Provider adapters, secure-storage integration, and the execution runtime are planned features, not completed capabilities.

## Dependency direction

- `app/` composes the application and connects top-level navigation.
- `features/*/presentation` depends on feature-facing interfaces and view state, not directly on SQL or provider HTTP clients.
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

- Provider connections UI, API compatibility adapters, model-profile routing, and connection testing.
- Secure credential storage on Android, iOS, Windows, Linux, and macOS.
- Agent teams, task-graph scheduling, bounded execution, approval workflows, and persisted run recovery.
- Pixel-art office rendering and accessible activity/timeline views.
- Native platform adapters beyond the capabilities required by implemented features.
