# Astra Office — Cross-Platform Multi-Agent Architecture

- **Status:** Architecture baseline
- **Pattern:** Local-first modular monolith, ports-and-adapters
- **Application:** One shared Flutter/Dart codebase
- **Targets:** Android, iOS, Windows, Linux, macOS
- **AI:** User-managed cloud provider connections (BYOK)
- **Execution:** Multi-agent orchestration with bounded concurrency

## 1. Core decisions

Astra Office is one Flutter product, not five separately maintained applications. Shared Dart code owns domain rules, agent configuration, orchestration, provider contracts, persistence abstractions, and most presentation logic.

The MVP has no mandatory Astra-hosted backend. Users connect their own AI provider accounts and pay providers directly under their own terms.

Principles:
1. Shared business logic across all target platforms.
2. Platform capabilities isolated behind adapters.
3. User-managed provider connections and model profiles.
4. Multi-agent coordination is a core runtime capability.
5. Local persistence is the source of truth.
6. Explicit permissions, budgets, and human approval.
7. Execution is inspectable and recoverable.

## 2. System context

```mermaid
flowchart TB
  subgraph APP["Astra Office — shared Flutter application"]
    UI["Responsive Flutter UI"]
    USE["Application use cases"]
    DOMAIN["Shared Dart domain"]
    ORCH["Multi-agent orchestrator"]
    REG["Provider registry"]
    PORTS["Platform capability ports"]
    REPOS["Repository interfaces"]
    UI --> USE
    USE --> DOMAIN
    USE --> ORCH
    ORCH --> DOMAIN
    ORCH --> REG
    USE --> REPOS
    USE --> PORTS
  end
  REG --> ADAPTERS["Provider adapters"]
  ADAPTERS --> API1["User AI API A"]
  ADAPTERS --> API2["User AI API B"]
  ADAPTERS --> API3["Custom OpenAI-compatible endpoint"]
  REPOS --> DB[("Local SQLite / Drift")]
  PORTS --> OS["Android / iOS / Windows / Linux / macOS APIs"]
```

## 3. Layer boundaries

### Presentation

Flutter screens, adaptive navigation, pixel-art office, agent profiles, task boards, provider settings, approvals, and accessible list alternatives. UI code never calls provider SDKs or SQL directly.

### Application

Use cases: CreateCompany, AddProviderConnection, TestProviderConnection, CreateAgent, CreateTeam, SubmitGoal, ApproveAction, RunTask, CancelRun, ExportCompanyData. Coordinates domain services and repositories.

### Domain

Framework-independent Dart entities, value objects, policies, state machines, events, and interfaces. It must be testable without Flutter widgets, network access, or a database.

### Orchestration

The coordinator/planner, task graph, assignment policy, execution scheduler, context builder, agent messaging, result aggregation, approval gates, budget enforcement, cancellation, and recovery.

### Infrastructure

SQLite/Drift repositories, secure-storage adapter, provider adapters, HTTP/streaming clients, export/import, and platform-specific integrations.

### Office renderer

Reads persisted and live application state. Renders rooms, workstations, sprites, and status indicators. It does not own task execution. Start with CustomPainter and sprite sheets; adopt Flame only if complexity justifies it.

## 4. Cross-platform capability ports

Shared code must not assume every operating system exposes identical features. Define narrow interfaces such as:

- `SecureSecretStore`: store, retrieve, delete credentials.
- `FileAccess`: open/save user-selected files and export backups.
- `NotificationService`: local notifications where supported and permitted.
- `AppLifecycleService`: observe foreground/background transitions.
- `WindowService`: desktop window sizing and behavior.
- `ShareService`: native share sheet or desktop equivalent.

Each adapter reports capability availability. If unavailable, provide a clear fallback. Use maintained Flutter plugins when possible; isolate native Kotlin, Swift, C++, or Linux integration behind adapter packages only when necessary.

## 5. Adaptive UI strategy

- **Compact:** bottom navigation, one primary pane, touch-first controls, simplified office overview.
- **Medium:** navigation rail, optional master-detail view, touch and pointer support.
- **Expanded:** sidebar, multi-pane workspaces, keyboard shortcuts, pointer interactions, resizable panels where useful.

The pixel-art office is not the only way to access functionality. An accessible agent list, task board, and activity timeline expose the same essential state. Test compact, medium, and expanded breakpoints.

## 6. Multi-agent runtime

### Runtime components

- **Coordinator:** owns the overall run, delegates work, tracks completion, and composes the final report.
- **Planner:** proposes a structured plan and dependency graph.
- **Agent registry:** resolves configured agents, roles, skills, availability, and model profiles.
- **Scheduler:** selects ready tasks and enforces concurrency and budget limits.
- **Context builder:** assembles only the relevant company, project, task, and memory context.
- **Agent executor:** invokes the selected model through the provider registry.
- **Message bus:** persists structured handoffs and agent messages.
- **Tool gateway:** validates tool requests and checks permissions.
- **Approval manager:** pauses consequential operations for user approval.
- **Run monitor:** records status, usage, errors, cancellation, and recovery events.
- **Result aggregator/reviewer:** validates outputs and produces the final result.

### Collaboration flow

```mermaid
flowchart TD
  USER["User goal"] --> COORD["Coordinator"]
  COORD --> PLAN["Planner creates task graph"]
  PLAN --> REVIEW["User reviews plan"]
  REVIEW --> SCHED["Scheduler"]
  SCHED --> A1["Research agent"]
  SCHED --> A2["Design agent"]
  SCHED --> A3["Developer agent"]
  A1 --> MSG["Persisted handoffs and shared task outputs"]
  A2 --> MSG
  A3 --> MSG
  MSG --> QA["Reviewer / QA agent"]
  QA --> AGG["Coordinator aggregates result"]
  AGG --> USEROUT["Final report for user"]
```

### Task graph and scheduling

Represent a run as a directed acyclic graph (DAG). A task becomes eligible only when all dependencies are complete. Detect cycles and reject invalid plans. Independent ready tasks may execute concurrently up to a user-configurable maximum. The initial release must use conservative defaults and a hard upper bound.

A scheduler, not an LLM, controls assignment, dependencies, concurrency, retries, and run state. A model may suggest a plan or agent, but the application validates it before execution.

### Agent communication

Agent messages are structured and persisted with sender, recipient, run, task, type, payload, and timestamp. Handoffs reference task outputs rather than copying unlimited conversation history. Agents do not share all private memory by default.

### Execution lifecycle

```mermaid
stateDiagram-v2
  [*] --> Planned
  Planned --> Ready: dependencies satisfied
  Ready --> Assigned: scheduler assigns
  Assigned --> Running: executor starts
  Running --> WaitingApproval: protected action requested
  WaitingApproval --> Running: user approves
  WaitingApproval --> Cancelled: user rejects
  Running --> Completed: output validated
  Running --> Failed: terminal error
  Failed --> Ready: bounded retry
  Completed --> [*]
  Cancelled --> [*]
```

Persist transitions and events. UI animation derives from runtime state; it never invents progress.

## 7. Provider registry and BYOK design

### Separation of concepts

- **Provider adapter:** implementation of a specific API protocol.
- **Provider connection:** user's endpoint and credential configuration for that adapter.
- **Model profile:** a model identifier plus supported parameters and capabilities.
- **Agent assignment:** which model profile an agent uses.

One provider connection can expose multiple model profiles. Multiple connections can point to different providers or accounts. Agents can use different models within the same run.

### Single-connection default and adaptive routing

Astra Office must be fully useful with **one provider connection and one model**. Connecting multiple APIs is optional, never a prerequisite for creating or running multiple agents.

- Every agent has a model assignment policy, not a mandatory unique API credential.
- The default policy is **Auto**: use the user's default available model profile for every agent.
- If only one usable model profile exists, all agents share it. The orchestrator still runs distinct agent roles, prompts, task contexts, and handoffs; it does not pretend that one model call is multiple independent models.
- If several profiles are configured, Auto may route tasks using declared capabilities, user preferences, availability, context limits, and budget constraints.
- The user can override routing globally, per team, or per agent, including forcing all agents to one model.
- If a preferred profile is unavailable or lacks a required capability, the router follows an explicit fallback policy and reports the fallback. It must not silently route to an unrelated endpoint.
- The UI should expose a simple default-model setup first. Advanced multi-provider routing belongs in optional settings.

The routing policy is deterministic application logic. The model may recommend a profile, but it cannot select credentials, bypass user limits, or change routing policy itself.

### Adapter contract

Conceptual Dart contract:

```dart
abstract interface class AiProviderAdapter {
  String get adapterId;
  ProviderCapabilities get capabilities;

  Future<ConnectionTestResult> testConnection(
    ProviderConnectionConfig config,
    SecretReader secrets,
  );

  Future<ModelCatalog> listModels(
    ProviderConnectionConfig config,
    SecretReader secrets,
  );

  Future<AiResponse> generate(
    ProviderConnectionConfig config,
    ModelProfile model,
    AiRequest request,
    SecretReader secrets,
  );

  Stream<AiStreamEvent> stream(
    ProviderConnectionConfig config,
    ModelProfile model,
    AiRequest request,
    SecretReader secrets,
  );
}
```

This is an architectural contract sketch, not implemented code. A real interface must define cancellation, timeout, normalized errors, usage metadata, tool calling, structured output, and streaming semantics.

### Initial compatibility strategy

Implement a generic OpenAI-compatible adapter first. It accepts a user-configured HTTPS base URL, API key, and model ID. Support only the protocol features verified by contract tests. Provider-specific APIs with incompatible authentication or payload formats need dedicated adapters.

Do not expose a misleading "any API" option. The UI must show which adapter/protocol is selected and its limitations.

### Credential lifecycle

1. User enters credentials in the provider settings UI.
2. Input is validated and tested without logging the secret.
3. Secret is stored through the platform secure-storage adapter.
4. Database stores only a secret reference.
5. Requests retrieve the secret at call time and attach it in the adapter.
6. Removing a connection deletes its stored secret and handles dependent model/agent references safely.

Secure storage protects credentials at rest but cannot make client-side secrets impossible to extract from a compromised device. Never embed a shared Astra key. Remote endpoints must use HTTPS with normal TLS validation; no silent insecure fallback.

### Provider failures

Normalize authentication errors, rate limits, quota exhaustion, unsupported models, malformed responses, timeouts, and network errors. Retries must be bounded and must not repeat non-idempotent tool actions blindly.

## 8. Data and persistence

SQLite/Drift is the local source of truth. Repository interfaces are independent of Drift implementations. Use migrations and transactions for state transitions.

Core entities:
- Company, Department, Project
- ProviderConnection, ModelProfile
- Agent, AgentTeam, TeamMember
- Task, TaskDependency
- AgentMessage, AgentMemory
- ExecutionRun, AgentExecution, ExecutionEvent
- Approval, UsageRecord

Secrets are never stored in ordinary tables or exports. Backups must clearly exclude credentials and explain how users reconnect provider accounts after restore.

## 9. Lifecycle and background execution

Mobile operating systems may suspend or terminate apps. Persist run state and resume safely when the app returns to foreground. Do not promise continuous autonomous agent work while a mobile app is suspended. Use permitted background APIs only for bounded work.

Desktop can support longer active sessions but must still handle sleep, shutdown, process termination, network loss, and ambiguous provider timeouts.

## 10. Safety, permissions, and budgets

- Model output and tool arguments are untrusted.
- Orchestrator enforces policies; prompts are not security boundaries.
- No arbitrary shell execution in MVP.
- File tools are scoped to user-selected locations.
- External, destructive, or irreversible actions require approval.
- Bound maximum steps, tokens, spend estimate, concurrency, context size, and retries.
- Detect task cycles and invalid dependency graphs.
- Persist audit events while minimizing sensitive content.
- Never log credentials.

## 11. Testing strategy

- Domain and task-graph unit tests.
- Scheduler tests for dependency ordering, concurrency limits, cancellation, and retries.
- Provider adapter contract tests using mock servers and synthetic credentials.
- Secure-storage adapter tests on each supported OS.
- Repository and migration tests.
- Widget tests at compact, medium, and expanded breakpoints.
- Integration and smoke tests on Android, iOS, Windows, Linux, and macOS as CI capacity permits.
- Manual release validation on real devices and desktop systems.

## 12. Architecture decision records

Record significant decisions in `docs/architecture/decisions/` with context, decision, alternatives, consequences, and status.
