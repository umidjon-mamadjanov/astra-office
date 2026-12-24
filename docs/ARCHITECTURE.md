# Astra Office — Architecture

- **Status:** Initial architecture baseline
- **Pattern:** Modular monolith, local-first
- **Runtime:** Flutter / Dart client
- **AI inference:** User-configured cloud providers

## 1. Architecture principles

1. **Local-first:** Company data and workflow state live on the user's device.
2. **No mandatory central server:** The MVP can operate without Astra-hosted infrastructure.
3. **Provider abstraction:** Business logic depends on an AI provider interface, not a vendor SDK.
4. **Explicit boundaries:** UI, application workflows, domain models, persistence, and external services are separated.
5. **Inspectable execution:** Every task transition and agent handoff produces a traceable event.
6. **Least privilege:** Agents receive only the capabilities required for a task.
7. **Human control:** Consequential external actions require explicit approval.

## 2. High-level component diagram

```mermaid
flowchart TB
  UI[Flutter Presentation]
  APP[Application Services]
  DOMAIN[Domain Models and Policies]
  ORCH[Agent Orchestrator]
  DB[(SQLite / Drift)]
  SEC[Platform Secure Storage]
  PROVIDER[AI Provider Adapter]
  CLOUD[User-selected Cloud AI API]

  UI --> APP
  APP --> DOMAIN
  APP --> ORCH
  APP --> DB
  APP --> SEC
  ORCH --> DOMAIN
  ORCH --> DB
  ORCH --> PROVIDER
  PROVIDER --> CLOUD
```

## 3. Layer responsibilities

### Presentation

Flutter screens, navigation, responsive layouts, office rendering, agent profiles, task boards, settings, and accessibility semantics. Presentation code must not call provider APIs or SQL directly.

### Application

Use cases such as CreateCompany, CreateAgent, SubmitGoal, ApproveAction, RunTask, CancelExecution, and ExportCompanyData. This layer coordinates repositories and domain services.

### Domain

Framework-independent Dart entities, value objects, state machines, policies, and interfaces. Domain logic must be testable without Flutter widgets, network access, or a database.

### Infrastructure

SQLite/Drift repositories, secure-storage adapter, HTTP clients, provider adapters, file export, and platform-specific integrations.

### Office rendering

The office scene reads application state and renders sprites, rooms, furniture, and status indicators. It does not own agent execution logic. Start with Flutter CustomPainter and simple sprite sheets; introduce Flame only if scene complexity justifies it.

## 4. Agent execution lifecycle

```mermaid
stateDiagram-v2
  [*] --> Draft
  Draft --> Pending: user submits
  Pending --> Assigned: planner assigns
  Assigned --> Running: executor starts
  Running --> NeedsReview: approval required
  NeedsReview --> Running: user approves
  NeedsReview --> Cancelled: user rejects
  Running --> Completed: successful output
  Running --> Failed: unrecoverable error
  Failed --> Pending: user retries
  Pending --> Cancelled: user cancels
  Completed --> [*]
  Cancelled --> [*]
```

Every transition must be validated and persisted. UI status is derived from persisted execution state rather than independent animation timers.

## 5. Orchestration model

The initial orchestrator should use a bounded sequential workflow:

1. Validate the user's request and company context.
2. Ask the planner for a structured task plan.
3. Validate the plan against schema and configured limits.
4. Present the plan for user review.
5. Assign the next eligible task to an agent.
6. Build a minimal context for that agent.
7. Call the selected provider through an adapter.
8. Validate the response and any requested tool operation.
9. Pause for approval when required.
10. Persist output, usage metadata, and events.
11. Continue with the next dependency-ready task.
12. Produce a final summary.

Parallel execution is intentionally deferred until cancellation, concurrency limits, idempotency, and recovery behavior are tested.

## 6. Provider interface

The domain/application layer should depend on a small contract, conceptually:

```dart
abstract interface class AiProvider {
  String get providerId;

  Future<AiResponse> generate(AiRequest request);

  Stream<AiStreamEvent> stream(AiRequest request);

  Future<ModelCatalog> getModels();
}
```

This is an architectural sketch, not an implemented API. Provider-specific request formats, streaming protocols, errors, and usage fields belong inside adapters.

Provider adapters must:
- Validate model identifiers and request parameters.
- Apply request timeouts and bounded retries.
- Normalize provider errors.
- Avoid logging credentials or sensitive prompts.
- Support cancellation where the provider protocol permits it.
- Report usage only when returned by the provider.

## 7. Persistence

SQLite is the source of truth for local company and execution data. Drift provides typed queries and schema migrations.

Repository interfaces belong outside the database implementation. Database transactions should protect multi-record state transitions, such as assigning a task and creating its execution record.

Secrets are stored separately using the operating system's secure storage facilities. A database record may contain a key reference, never the credential value.

## 8. Security boundaries

- Cloud provider credentials are user-owned.
- The app must not ship with a shared provider key.
- All model-generated tool requests are untrusted.
- Tool adapters validate schema, user permissions, path scope, and operation type.
- External or destructive operations require a user approval step.
- No arbitrary shell execution in the MVP.
- File access, if introduced, must be scoped to user-selected locations.
- Logs must redact credentials and avoid unnecessary personal data.

## 9. Failure and recovery

Persist execution status before and after external calls. Treat network timeouts as potentially ambiguous outcomes: do not blindly repeat non-idempotent operations. Use execution IDs and idempotency keys where supported. Allow users to inspect, retry, or cancel recoverable tasks.

## 10. Platform considerations

Flutter provides a shared UI and application codebase across the selected platforms, but packaging, secure storage, file access, background execution, and signing remain platform-specific. Keep those details behind adapters and test them on real target environments.

## 11. Architecture decision records

Significant decisions should be recorded in `docs/architecture/decisions/` using numbered ADR files. Each ADR should include context, decision, alternatives, consequences, and status.
