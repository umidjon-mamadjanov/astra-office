# Astra Office — Cross-Platform Architecture

- **Status:** Initial architecture baseline
- **Pattern:** Modular monolith, local-first, ports-and-adapters
- **Application:** One Flutter/Dart codebase
- **Targets:** Android, iOS, Windows, Linux, macOS
- **AI inference:** User-configured cloud providers

## 1. Architecture decisions

Astra Office will be one product with one shared application codebase, not five independently developed apps.

Shared Dart modules contain domain rules, task orchestration, agent configuration, provider contracts, persistence abstractions, and most presentation logic. Platform-specific code is isolated behind capability interfaces and small adapters.

The architecture follows these rules:

1. **One product, shared core:** no duplicated business logic per operating system.
2. **Local-first:** company data and workflow state live on the user's device by default.
3. **No mandatory Astra server:** the MVP can operate without infrastructure owned by Astra.
4. **Platform ports:** file access, secure storage, notifications, lifecycle, and packaging are accessed through platform-aware interfaces.
5. **Provider abstraction:** business logic depends on an AI provider contract, not a vendor SDK.
6. **Responsive presentation:** layouts adapt to phone, tablet, and desktop form factors.
7. **Inspectable execution:** every task transition and agent handoff produces a traceable event.
8. **Least privilege and human control:** agents receive bounded capabilities; consequential external actions require approval.

## 2. System context

```mermaid
flowchart TB
  subgraph APP["Astra Office — one Flutter application"]
    UI["Responsive Flutter UI"]
    DOMAIN["Shared Dart domain and use cases"]
    ORCH["Agent orchestration"]
    REPOS["Repository interfaces"]
    ADAPTERS["Platform capability adapters"]
    PROVIDERS["AI provider adapters"]
    UI --> DOMAIN
    DOMAIN --> ORCH
    DOMAIN --> REPOS
    DOMAIN --> ADAPTERS
    ORCH --> PROVIDERS
  end

  REPOS --> DB[("Local SQLite database")]
  ADAPTERS --> OS["Android / iOS / Windows / Linux / macOS APIs"]
  PROVIDERS --> CLOUD["User-selected cloud AI APIs"]
```

## 3. Layer responsibilities

### Presentation

Flutter screens, navigation, responsive layouts, office rendering, agent profiles, task boards, settings, and accessibility semantics. Presentation code must not call provider APIs or SQL directly.

Use adaptive navigation:
- Compact phone: bottom navigation, single-pane flows, touch-sized controls.
- Medium tablet: navigation rail and optional master-detail layout.
- Expanded desktop: sidebar, multi-pane workspaces, keyboard shortcuts, pointer interactions, and resizable panels where justified.

The virtual office must have a usable non-canvas alternative: a semantic agent list and task view. This preserves accessibility and usability on small screens and devices where detailed scene interaction is inconvenient.

### Application

Use cases such as CreateCompany, CreateAgent, SubmitGoal, ApproveAction, RunTask, CancelExecution, and ExportCompanyData. This layer coordinates repositories and domain services.

### Domain

Framework-independent Dart entities, value objects, state machines, policies, and interfaces. Domain logic must be testable without Flutter widgets, network access, or a database.

### Infrastructure

SQLite/Drift repositories, secure-storage adapter, HTTP clients, provider adapters, file export, and platform-specific integrations.

### Office rendering

The office scene reads application state and renders sprites, rooms, furniture, and status indicators. It does not own agent execution logic. Start with Flutter CustomPainter and sprite sheets; introduce Flame only if scene complexity justifies it.

## 4. Platform capability ports

Shared code must not directly assume that a platform provides a particular capability. Define interfaces such as:

- `SecureSecretStore`: store, retrieve, and delete user credentials.
- `FileAccess`: open/save user-selected files and export backups.
- `NotificationService`: deliver local notifications where supported and permitted.
- `AppLifecycleService`: observe foreground/background transitions.
- `WindowService`: desktop window sizing and behavior where supported.
- `ShareService`: invoke native share sheets or desktop equivalents when available.

Each adapter must report capability availability. If a capability is unavailable, the UI must explain the limitation and provide a safe fallback. Do not silently pretend that a platform operation succeeded.

Use Flutter platform plugins where maintained and compatible. Use conditional imports or platform interface packages only when a plugin cannot provide the required behavior. Keep native Kotlin/Swift/C++/Linux code limited to platform-specific integration.

## 5. Target platform strategy

| Platform | Main interaction | Platform-specific concerns |
|---|---|---|
| Android | Touch-first, compact/medium layouts | App lifecycle, Android permissions, secure storage, APK/AAB signing |
| iOS | Touch-first, compact/medium layouts | App lifecycle, Keychain, sandbox, signing and App Store requirements |
| Windows | Pointer/keyboard, expanded layout | Window behavior, file dialogs, secure credential storage, installer/signing |
| Linux | Pointer/keyboard, expanded layout | Distribution packaging, file dialogs, desktop secret service availability |
| macOS | Pointer/keyboard, expanded layout | Keychain, sandbox/notarization and signing |

Builds and releases are validated independently for every target. A shared codebase does not imply identical background behavior, filesystem access, signing, or packaging.

## 6. High-level application components

- **Company module:** company profile, departments, settings.
- **Agent module:** agent identity, instructions, model selection, capabilities.
- **Project module:** project goals and lifecycle.
- **Task module:** tasks, dependencies, priorities, review.
- **Orchestration module:** planning, assignment, execution, retries, cancellation.
- **Provider module:** common cloud AI contract and vendor adapters.
- **Memory module:** user-visible agent and company memory.
- **Office module:** rooms, sprites, layout, animation and state visualization.
- **Persistence module:** repositories, migrations, backup and restore.
- **Platform module:** secure storage, files, notifications, lifecycle and window capabilities.

## 7. Agent execution lifecycle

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

## 8. Orchestration model

The initial orchestrator uses a bounded sequential workflow:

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

Parallel execution is deferred until cancellation, concurrency limits, idempotency, and recovery behavior are tested.

## 9. Provider interface

The domain/application layer depends on a small contract, conceptually:

```dart
abstract interface class AiProvider {
  String get providerId;
  Future<AiResponse> generate(AiRequest request);
  Stream<AiStreamEvent> stream(AiRequest request);
  Future<ModelCatalog> getModels();
}
```

This is an architectural sketch, not an implemented API. Provider-specific request formats, streaming protocols, errors, and usage fields belong inside adapters.

Provider adapters must validate model identifiers and parameters, apply timeouts and bounded retries, normalize errors, avoid logging credentials or sensitive prompts, support cancellation where possible, and report usage only when returned by the provider.

## 10. Persistence and secrets

SQLite is the source of truth for local company and execution data. Drift provides typed queries and schema migrations. Repository interfaces belong outside the database implementation.

Secrets are stored separately using operating-system secure storage where available. A database record may contain a key reference, never the credential value.

Secure storage protects credentials at rest but does not make a secret embedded in a distributed client impossible to extract from a compromised or instrumented device. Do not embed a shared Astra provider key. Clearly disclose that BYOK requests send relevant prompt/context data to the selected cloud provider. A future hosted proxy would require a separate security and cost design.

## 11. Security boundaries

- All model-generated tool requests are untrusted.
- Tool adapters validate schema, user permissions, path scope, and operation type.
- External or destructive operations require user approval.
- No arbitrary shell execution in the MVP.
- File access is scoped to user-selected locations.
- Logs redact credentials and avoid unnecessary personal data.
- App permissions are requested only when a feature needs them.

## 12. Lifecycle, networking, and background work

Mobile operating systems may suspend or terminate background applications. Do not promise continuous autonomous agent execution on mobile. Persist execution state and resume safely when the app returns to the foreground. Use background task APIs only for platform-permitted, bounded work.

Desktop platforms can support longer-running local sessions, but shutdown, sleep, network loss, and process termination must still be handled. Network calls need timeouts, cancellation, and recoverable task states.

## 13. Testing strategy

- Domain and orchestration unit tests run without a device.
- Repository tests use temporary databases and migration checks.
- Widget tests cover compact, medium, and expanded layouts.
- Adapter contract tests validate platform capability behavior.
- Integration tests run on representative Android, iOS, Windows, Linux, and macOS environments as CI capacity permits.
- Release candidates receive manual tests on actual target devices.

## 14. Failure and recovery

Persist execution status before and after external calls. Treat network timeouts as potentially ambiguous outcomes: do not blindly repeat non-idempotent operations. Use execution IDs and idempotency keys where supported. Allow users to inspect, retry, or cancel recoverable tasks.

## 15. Architecture decision records

Significant decisions are recorded in `docs/architecture/decisions/` using numbered ADR files. Each ADR includes context, decision, alternatives, consequences, and status.
