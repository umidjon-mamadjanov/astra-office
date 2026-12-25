# ADR-0002: User-managed AI providers and multi-agent orchestration

- **Status:** Accepted
- **Date:** 2026-12-24

## Context

Astra Office must let users bring their own AI API credentials and model choices. A company must support multiple specialized agents collaborating on tasks. The MVP has no budget or requirement for an Astra-operated server.

## Decision

1. Add a provider registry and adapter contract. Users manage provider connections, API credentials, endpoints where supported, and model profiles.
2. Implement a generic OpenAI-compatible adapter first. Add dedicated adapters for incompatible provider protocols.
3. Allow different agents to use different model profiles, including different provider connections.
4. Make multi-agent orchestration a core application service: coordinator, planner, scheduler, specialist agents, structured handoffs, task dependency graph, bounded concurrency, review, and result aggregation.
5. Keep orchestration state and company data local-first, with no mandatory Astra backend.
6. Store credentials in platform secure storage where available; never embed a shared Astra API key.
7. Enforce budgets, permissions, and approval gates in application code, not through prompts alone.

## Consequences

### Positive

- Users choose their own AI providers and accounts.
- No central Astra AI infrastructure is required for the MVP.
- Different agents can use different model profiles.
- Provider integrations can evolve behind stable interfaces.
- Agent collaboration is inspectable and bounded.

### Trade-offs

- Compatibility depends on implemented adapters; arbitrary API protocols are not automatically supported.
- Client-side credentials cannot be fully protected on compromised devices.
- Multi-agent concurrency increases provider costs and requires strict runtime limits.
- Mobile operating systems limit continuous background execution.

## Alternatives considered

- One hard-coded AI provider: rejected because users must bring their own APIs.
- An Astra-hosted proxy and shared API key: rejected due to hosting cost, credential custody, and operational burden.
- Unbounded autonomous agents: rejected due to cost, safety, and recoverability risks.
