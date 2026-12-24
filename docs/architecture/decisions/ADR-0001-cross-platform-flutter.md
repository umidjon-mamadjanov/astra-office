# ADR-0001: One Flutter codebase with platform capability adapters

- **Status:** Accepted
- **Date:** 2026-12-24
- **Decision owners:** Astra Office maintainers

## Context

Astra Office must support Android, iOS, Windows, Linux, and macOS while being maintainable by a small team without dedicated servers or separate platform teams.

## Decision

Use one Flutter/Dart application codebase for all five targets. Keep domain rules, agent orchestration, provider abstractions, and persistence contracts shared. Isolate platform-dependent behavior behind capability interfaces and platform plugins/adapters.

Use responsive UI breakpoints and adaptive navigation for compact phone, medium tablet, and expanded desktop layouts. Keep the pixel-art office as one presentation mode and provide accessible list/detail alternatives.

## Consequences

### Benefits

- Shared business logic and product behavior.
- Lower maintenance cost than five separate applications.
- Consistent company data model and agent workflows.
- Platform-specific functionality can evolve behind stable interfaces.

### Trade-offs

- Native capabilities still require per-platform validation and sometimes native code.
- Packaging, signing, permissions, secure storage, and background execution differ by OS.
- A single codebase does not guarantee identical performance or feature parity on every target.

## Alternatives considered

- Separate native apps for each operating system: rejected due to duplicated effort and maintenance.
- Flutter UI with a mandatory remote Python backend: rejected for the MVP because it requires hosting and network infrastructure.
- Flutter plus an embedded Python runtime on every platform: rejected because it increases packaging, compatibility, and maintenance complexity without a demonstrated MVP need.

## Validation

Before a platform is declared release-supported, CI and manual smoke tests must verify its build, launch, persistence, provider connectivity, and essential workflows.
