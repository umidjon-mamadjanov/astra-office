# ADR-0003: Single-provider default with adaptive multi-provider routing

- **Status:** Accepted
- **Date:** 2026-12-24
- **Decision owners:** Astra Office project

## Context

Astra Office is a multi-agent application, but users should not need to connect a separate AI API for every employee. Requiring multiple provider accounts would add cost, setup friction, and unnecessary complexity. At the same time, advanced users may want to connect several providers or model profiles and distribute work between them.

## Decision

1. One provider connection and one usable model must be sufficient to run every agent role.
2. Multiple provider connections are optional.
3. The default agent model assignment is `Auto`, which resolves to the user's default usable model profile.
4. With only one usable profile, all agents use that profile while retaining distinct roles, instructions, task contexts, and persisted collaboration handoffs.
5. With multiple profiles, the application may route tasks using declared model capabilities, user preferences, availability, context limits, and budget constraints.
6. Users can override routing globally, per team, or per agent, including pinning all agents to one model.
7. Fallback behavior must be explicit, bounded, and visible. The application must not silently switch to an unrelated provider or exceed user-defined limits.
8. Provider selection, credential access, budgets, and execution policy remain under application control; an LLM cannot grant itself access or change these policies.

## Routing behavior

The initial MVP should implement a simple policy:

- Resolve an explicit agent override first.
- Otherwise resolve a team-level override.
- Otherwise use the global default model profile.
- If the selected profile is unavailable, apply only a user-approved fallback; otherwise pause the affected task and report the problem.

Capability-aware automatic routing across multiple profiles can be added incrementally after the basic single-profile path is reliable.

## Consequences

### Positive

- Low-friction onboarding: one API connection activates the whole virtual office.
- Users can control spending by using one model for all agents.
- Advanced users can distribute work across multiple models without changing agent/team structure.
- Agent roles and orchestration remain independent from provider vendor choices.

### Trade-offs

- A single model may be less capable at some specialist tasks than a dedicated model.
- Multiple agents sharing one model do not become independent models; they are separate orchestrated roles and executions.
- Automatic routing requires trustworthy capability metadata and careful fallback behavior.
- Provider quotas and rate limits may become a bottleneck when many agents share one connection.

## Implementation notes

- Store provider connections, model profiles, and agent routing policies as separate domain concepts.
- Use a single global default model profile in the first usable release.
- Keep per-agent overrides and capability-based routing behind later increments unless needed for the MVP.
- Add tests proving that one connection can serve multiple agents and that missing profiles never cause silent credential/provider switching.
