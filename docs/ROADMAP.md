# Astra Office — Roadmap

This roadmap is outcome-based. A phase is complete only when its acceptance criteria pass; dates are intentionally omitted until scope and capacity are known.

## Phase 0 — Project foundation

- [x] Create public GitHub repository.
- [x] Select product direction: pixel-art virtual office, cloud AI, open source.
- [x] Establish initial product and architecture documentation.
- [ ] Add Flutter project scaffold.
- [ ] Add formatting, analysis, and test commands.
- [ ] Add CI for formatting, static analysis, and tests.
- [ ] Add first architecture decision records.

**Exit criteria:** A clean Flutter application builds on the primary development platform and automated checks pass.

## Phase 1 — App shell and local company

- [ ] Responsive app shell and navigation.
- [ ] Astra Office design tokens and typography.
- [ ] Company creation and editing.
- [ ] Department CRUD.
- [ ] SQLite/Drift schema and migrations.
- [ ] Local export and backup baseline.

**Exit criteria:** Users can create a company and departments; data survives app restarts.

## Phase 2 — Pixel-art office

- [ ] Initial office scene and grid/layout model.
- [ ] Rooms, furniture, and workstations.
- [ ] Agent sprite and idle/work states.
- [ ] Agent selection and detail panel.
- [ ] Responsive mobile and desktop scene controls.

**Exit criteria:** The office accurately reflects persisted agent and task state on the primary target platforms.

## Phase 3 — Agent and provider foundation

- [ ] Agent profiles and prompt configuration.
- [ ] Provider abstraction and secure credential storage.
- [ ] First cloud provider adapter.
- [ ] Model selection and connection test.
- [ ] Streaming response handling where supported.
- [ ] Usage metadata and error states.

**Exit criteria:** A user can configure their own provider and receive a response without exposing credentials.

## Phase 4 — Tasks and orchestration

- [ ] Projects and task management.
- [ ] Structured plan generation and validation.
- [ ] Sequential task assignment and handoff.
- [ ] Execution event log.
- [ ] Cancellation and retry handling.
- [ ] Human approval workflow.

**Exit criteria:** A bounded multi-agent workflow completes, records its outputs, and pauses before protected actions.

## Phase 5 — Memory and integrations

- [ ] User-visible agent memory controls.
- [ ] Company knowledge and project context.
- [ ] Import/export improvements.
- [ ] Carefully scoped integrations.
- [ ] Permission and audit UI.

**Exit criteria:** Memory and integrations are inspectable, controllable, and covered by tests.

## Phase 6 — Cross-platform release

- [ ] Android packaging and device testing.
- [ ] Windows packaging and testing.
- [ ] Linux packaging and testing.
- [ ] macOS packaging and testing.
- [ ] iOS build/signing and device testing.
- [ ] Accessibility, performance, and security review.
- [ ] Release notes and installation guide.

**Exit criteria:** Each platform has a reproducible build and documented known limitations.

## Deferred ideas

- Hosted sync and collaboration.
- Web client.
- Agent marketplace.
- Parallel multi-agent execution.
- Plugin ecosystem.
- Optional self-hosted orchestration service.

Deferred items must not delay the local-first MVP.
