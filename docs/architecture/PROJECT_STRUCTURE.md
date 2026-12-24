# Astra Office — Project Structure

The codebase uses a **feature-first modular monolith**. Features own their presentation and, as they become real, their application, domain, and data code. Shared infrastructure stays outside feature folders only when it is genuinely reused.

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
│   │   ├── domain/
│   │   └── presentation/
│   ├── company/
│   │   ├── data/
│   │   └── domain/
│   ├── office/
│   │   └── presentation/
│   ├── settings/
│   │   └── presentation/
│   └── tasks/
│       └── presentation/
└── main.dart

test/
├── app/
│   └── app_shell_test.dart
└── core/
    └── database/
        └── astra_database_test.dart
```

## Feature growth convention

When a feature needs business logic or persistence, expand that feature locally:

```text
features/<feature>/
├── domain/          # Framework-independent entities, policies, contracts
├── application/     # Use cases and orchestration within the feature
├── data/            # Repository implementations and data mapping
└── presentation/    # Screens, widgets, and view models
```

Do not create empty layers or placeholder abstractions in advance. A layer is introduced when it has real responsibilities and tests.

## Dependency direction

- `app/` composes the application and connects top-level navigation.
- `features/*/presentation` depends on its feature's application-facing interfaces, not directly on SQL or provider HTTP clients.
- `features/*/domain` must not import Flutter, plugins, or infrastructure packages.
- `core/` contains small, stable primitives shared by multiple features. It must not become a dumping ground for feature-specific code.
- Platform integrations are added behind narrow interfaces when the first real use case requires them.
- Feature modules must not import another feature's private implementation. Cross-feature communication goes through explicit application contracts or shared domain types.

## Responsive layout baseline

- Compact: width up to 599 logical pixels; bottom navigation.
- Medium: 600–839 logical pixels; navigation rail with labels.
- Expanded: 840 logical pixels and above; extended navigation rail.

These are initial design thresholds, not device classifications. Layouts must respond to available window width.

## Deliberately deferred

- Drift and drift_flutter provide the local SQLite database. Schema changes are versioned through AstraDatabase migrations.
- Company and agent persistence currently use feature-owned repositories. Presentation screens consume repositories through the app composition root.
- Provider adapters, secure credential storage, Riverpod, GoRouter, and native platform adapters remain deferred until their first concrete use case and platform tests.
- Raw SQL is kept inside the data layer. UI code must not issue SQL or depend on database table names.
- API secrets must never be stored in SQLite. Persist only a reference to a platform secure-storage entry.
