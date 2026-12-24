# ADR-0001: Cross-platform BYOK multi-agent architecture

- **Status:** Accepted
- **Date:** 2026-12-24

## Context

Astra Office must run on Android, iOS, Windows, Linux, and macOS; let each user configure their own AI API credentials and models; and support multiple agents collaborating on company work. The project has no budget or requirement for an Astra-operated server in its MVP.

## Decision

1. Use one shared Flutter/Dart application with platform-specific capabilities isolated behind adapters.
2. Use a local-first architecture with SQLite/Drift and no mandatory central backend.
3. Implement a provider registry and adapter interface. Users manage provider connections, API credentials, endpoint settings where supported, and model profiles.
4. Implement a generic OpenAI-compatible adapter first; add dedicated adapters for incompatible provider protocols.
5. Make multi-agent orchestration a core application service: coordinator, planner, scheduler, specialist agents, structured handoffs, task dependency graph, bounded concurrency, review, and result aggregation.
6. Store credentials in platform secure storage where available; never embed a shared Astra key.
7. Enforce budgets, permissions, and approval gates in application code, not through prompts alone.

## Consequences

### Positive

- One product codebase serves all initial platforms.
- Users choose and pay their own AI providers.
- No central Astra infrastructure is required for the MVP.
- Different agents can use different model profiles.
- Provider and platform integrations can evolve behind stable interfaces.

### Trade-offs

- Secure storage and packaging require per-platform validation.
- Client-side credentials cannot be fully protected on compromised devices.
- Provider compatibility depends on the implemented adapter protocol.
- Mobile operating systems limit continuous background execution.
- Multi-agent concurrency increases cost and requires strict runtime limits.

## Alternatives considered

- Separate native apps: rejected due to duplicated business logic and maintenance.
- One mandatory Astra-hosted AI proxy: rejected due to hosting cost, credential custody, and operational burden.
- A single hard-coded AI provider: rejected because users must bring their own APIs.
- Unbounded autonomous agents: rejected due to cost, safety, and recoverability risks.
