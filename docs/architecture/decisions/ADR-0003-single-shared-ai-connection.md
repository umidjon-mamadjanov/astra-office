# ADR-0003: One shared AI connection by default

- **Status:** Accepted
- **Date:** 2026-12-24

## Context

Astra Office is intended to be usable without asking people to configure a separate API connection for every AI employee. Requiring multiple API accounts or keys would add cost, setup friction, and unnecessary complexity.

## Decision

1. The normal setup requires one user-managed AI provider connection and one company-wide default model.
2. Every agent inherits the shared default connection and model unless an explicit override is configured.
3. When the selected adapter can reliably discover multiple models accessible to the user and has sufficient capability metadata, Astra Office may resolve a suitable model for a task.
4. If only one model is configured, or model discovery/capability metadata is unavailable, all agents use the shared default model. The app must not pretend that it can switch models when it cannot.
5. Additional provider connections and per-agent model overrides are optional advanced settings.
6. Provider selection, model selection, and fallback behavior are enforced by application code and are visible to the user. The app must not silently route prompts to an unconfigured provider.

## Consequences

### Positive

- One API connection is sufficient to activate the whole team.
- Users can start without managing multiple credentials.
- Advanced users retain the option to distribute workloads across models or providers.
- Capability-aware selection can improve task/model matching where the provider supports it.

### Trade-offs

- A single model may be less effective for some specialist tasks than a dedicated model.
- Automatic selection is limited by the provider's model catalog, account access, and reliable capability metadata.
- A shared connection concentrates rate limits and usage under one provider account.

## Alternatives considered

- Require a separate API key for each agent: rejected due to setup burden and unnecessary credential duplication.
- Claim automatic routing across all providers and models: rejected because model catalogs and capabilities are not universally discoverable or comparable.
