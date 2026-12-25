# Astra Office — Roadmap

This roadmap is outcome-based. A phase is complete only when its acceptance criteria pass. Dates are omitted until scope and capacity are known.

## Phase 0 — Product and architecture foundation

- [x] Create public GitHub repository.
- [x] Select pixel-art virtual office and open-source direction.
- [x] Define five initial target platforms and shared Flutter architecture.
- [x] Define BYOK provider connections and provider adapter model.
- [x] Define multi-agent orchestration as a core capability.
- [x] Add the initial Flutter application scaffold and welcome screen.
- [x] Add formatting, static analysis, and widget test commands.
- [x] Add GitHub Actions CI for formatting, analysis, and tests.
- [x] Add architecture decision records.

**Exit criteria:** Product and architecture baseline is documented; the minimal Flutter shell exists; formatting, static analysis, and widget tests pass in CI. Platform-specific installable builds are validated in Phase 1 and Phase 6, not implied by this milestone.

## Phase 1 — Cross-platform application foundation

- [ ] Complete the shared Flutter/Dart project structure.
- [ ] Add responsive design system: compact, medium, expanded.
- [ ] Add app navigation and adaptive workspace shell.
- [ ] Add platform capability interfaces.
- [ ] Add secure-storage adapter and capability checks.
- [ ] Add SQLite/Drift schema and migrations.
- [ ] Add company and department CRUD.
- [ ] Add local backup/export baseline.
- [ ] Generate and validate platform runner projects for the initial target matrix.

**Exit criteria:** Company data persists across restarts; the app shell builds and launches on at least Android and one desktop target, with remaining targets added to the validation matrix.

## Phase 2 — Pixel-art office

- [ ] Initial grid/layout and office scene.
- [ ] Rooms, furniture, and workstations.
- [ ] Agent sprite sheets and status animations.
- [ ] Agent selection and details.
- [ ] Accessible agent list and task timeline.
- [ ] Compact phone and expanded desktop interactions.

**Exit criteria:** Office visuals reflect actual persisted agent/task state; all core functions remain available without the canvas.

## Phase 3 — BYOK provider platform

- [ ] Provider registry and adapter contract.
- [x] Add/edit/remove provider connections.
- [x] Secure API-key storage.
- [x] Custom HTTPS base URL and model ID fields for compatible adapter.
- [x] Connection test and normalized errors.
- [ ] Model profile management.
- [x] First OpenAI-compatible adapter with contract tests.
- [x] Per-agent model assignment.
- [ ] Usage and budget visibility.

**Exit criteria:** User can add their own API connection, test it, select a model, and assign it to an agent without any Astra-hosted key.

## Phase 4 — Multi-agent runtime

- [x] Execute an assigned task with its agent's configured model.
- [x] Persist execution run state, task result/error messages, and terminal task status.
- [ ] Agent profiles, roles, skills, and permissions.
- [ ] Team creation with coordinator and specialists.
- [ ] Structured planner output and schema validation.
- [ ] Task graph and dependency validation.
- [ ] Agent assignment and persisted handoffs.
- [ ] Bounded scheduler and concurrency limits.
- [ ] Shared task context and scoped memory.
- [ ] Execution event log, cancellation, timeout, and retry.
- [ ] Human approval gate and reviewer workflow.
- [ ] Result aggregation and final report.

**Exit criteria:** A coordinator delegates a goal to at least two specialist agents; independent tasks run within a bounded concurrency limit; outputs and handoffs are persisted and reviewable.

## Phase 5 — Integrations and advanced memory

- [ ] User-visible agent and company memory controls.
- [ ] Search/retrieval for approved project knowledge.
- [ ] Carefully scoped GitHub and file integrations.
- [ ] Tool permission management and audit UI.
- [ ] Additional provider adapters based on user demand.

**Exit criteria:** Integrations are permissioned, inspectable, recoverable, and covered by tests.

## Phase 6 — Cross-platform release

- [ ] Android build, signing, and device testing.
- [ ] iOS build, signing, and device testing.
- [ ] Windows packaging and testing.
- [ ] Linux packaging and testing.
- [ ] macOS packaging, signing, and testing.
- [ ] Accessibility, performance, and security review.
- [ ] Installation guides and release notes.

**Exit criteria:** Every claimed supported platform has a reproducible build, platform smoke tests, and documented limitations.

## Deferred

- Hosted synchronization and multi-user collaboration.
- Web client.
- Agent marketplace and plugin ecosystem.
- Optional self-hosted orchestration service.
- Continuous mobile background execution (not guaranteed by OS platforms).

Deferred features must not block the local-first MVP.
