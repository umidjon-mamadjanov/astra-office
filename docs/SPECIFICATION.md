# Astra Office — Product & Technical Specification

- **Status:** Updated architecture baseline
- **Product:** Astra Office
- **License:** Apache License 2.0
- **Application model:** Local-first, cross-platform Flutter client with user-managed cloud AI connections
- **Targets:** Android, iOS, Windows, Linux, macOS

## 1. Product summary

Astra Office lets a user create a virtual company staffed by multiple configurable AI agents. Agents have roles, skills, instructions, memory, model assignments, and explicit permissions. They collaborate on projects through a multi-agent orchestration engine that plans work, delegates tasks, tracks dependencies, passes context, reviews outputs, and reports results.

A 2D pixel-art office visualizes real agent and task state. It is not a decorative simulation: an agent's animation must reflect its actual execution status.

## 2. Non-negotiable product decisions

1. One shared Flutter/Dart codebase for all five initial target platforms.
2. Users connect one AI API and select one default model for the company (BYOK); additional connections and per-agent overrides are optional.
3. Multiple agents collaborate as a team; multi-agent orchestration is a core product capability, not an optional chat feature.
4. Company data and orchestration state are local-first.
5. No Astra-operated server or shared Astra API key is required for the MVP.
6. The product is provider-agnostic through a documented adapter interface.
7. Platform-specific behavior is isolated behind capability adapters.

## 3. Goals and non-goals

### Goals

- Create and customize companies, departments, projects, and agents.
- Connect one AI API once and let all agents share its default model; optionally configure advanced model or provider overrides.
- Support agent delegation, handoffs, task dependencies, review, and bounded parallel execution.
- Visualize agent activity through a responsive pixel-art office and accessible list-based alternatives.
- Keep user data on-device by default.
- Provide predictable permission, approval, cost, and execution controls.

### MVP non-goals

- Astra-hosted proxy, shared API credentials, or paid central infrastructure.
- Cloud synchronization or multi-user collaboration.
- Web deployment.
- Arbitrary support for every API protocol without an adapter.
- Unrestricted shell, filesystem, browser, or network access for agents.
- Guaranteed autonomous background execution while a mobile app is suspended.
- Autonomous external actions without user approval.

## 4. Target platforms and shared-code strategy

| Platform | UX profile | Platform-specific validation |
|---|---|---|
| Android | Touch-first, compact/medium | Lifecycle, secure storage, permissions, APK/AAB |
| iOS | Touch-first, compact/medium | Keychain, sandbox, lifecycle, signing |
| Windows | Keyboard/pointer, expanded | Window behavior, file dialogs, secure storage, installer |
| Linux | Keyboard/pointer, expanded | Packaging, file dialogs, secret-service availability |
| macOS | Keyboard/pointer, expanded | Keychain, sandbox, signing/notarization |

All business logic, orchestration, provider contracts, and data models are shared Dart code. Native code is limited to platform adapters when a maintained Flutter plugin cannot satisfy a requirement. Compact, medium, and expanded layouts must be tested independently.

A shared codebase does not mean identical OS capabilities. The app must detect unsupported capabilities and provide a clear fallback.

## 5. Functional requirements

### FR-01: Company and department management

Users can create, edit, export, and delete local companies and their departments.

### FR-02: Virtual office

Show a 2D pixel-art office with rooms, workstations, agent sprites, and status indicators. Selecting an agent opens its profile and current work. Provide an accessible list view with the same information.

### FR-03: Agent management

Users can create, clone, edit, pause, and remove agents. Each agent has:
- Identity: name, avatar, role, department.
- Instructions: system instructions and communication style.
- Capabilities: skills and allowed tools.
- AI configuration: provider connection, model ID, model options.
- Memory: scope, retention, and user controls.
- Permissions: allowed operations and approval requirements.
- Runtime state: idle, planning, working, waiting, reviewing, completed, or failed.

### FR-04: User-managed provider connections (BYOK)

Users can add, edit, test, disable, and delete provider connections. The default setup requires only one connection and one company-wide default model. All agents inherit it automatically. A connection may include:
- Provider adapter/type.
- User-defined display name.
- API key or other provider credential.
- Optional API base URL, where the adapter supports it.
- Model identifier selected from a fetched list or entered manually.
- Optional supported request parameters.

The app must distinguish a **provider connection** from a **model configuration**. One connection may expose multiple models. If reliable model discovery and capability metadata are available, Astra Office may select a suitable model for each task. If there is only one configured model, or discovery is unsupported, all agents use that shared default. Per-agent model/provider overrides are optional advanced settings.

The first adapter should support an OpenAI-compatible chat-completions-style API with configurable HTTPS base URL and model ID. This does not imply compatibility with every provider-specific feature. Additional incompatible APIs need dedicated adapters and tests.

The UI must validate required fields, offer a connection test, display normalized errors, and never expose credentials after saving. Users remain responsible for provider account eligibility, terms, quotas, and billing.

### FR-05: Multi-agent team management

Users can create teams containing a coordinator and specialist agents. The coordinator can propose a plan and delegate tasks to suitable agents. Specialist agents return structured outputs and status updates. A reviewer agent or the user can inspect results before a task is marked complete.

Agents communicate through persisted task handoffs and structured messages, not through an uncontrolled free-form group chat alone.

### FR-06: Multi-agent orchestration

The orchestration engine must support:
- Goal intake and structured plan generation.
- Task decomposition and dependency graphs.
- Agent selection by role, skills, availability, and configured model.
- Assignment and delegation.
- Bounded context sharing between agents.
- Sequential handoffs and parallel execution of independent tasks.
- Configurable maximum concurrent agents and execution budgets.
- Cancellation, retry, timeout, and recovery.
- Result aggregation and final reporting.
- Full execution and handoff history.

For the first implementation, support a bounded workflow with at least three agents. Start with deterministic task ordering and controlled concurrency; do not build an unrestricted autonomous swarm.

### FR-07: Task and project management

Projects contain goals and tasks. Tasks include title, description, status, priority, assigned agent, dependencies, timestamps, outputs, and execution references.

Statuses: `draft`, `pending`, `assigned`, `running`, `blocked`, `needs_review`, `completed`, `failed`, and `cancelled`.

### FR-08: Human approval and permissions

Every tool has a declared permission scope. Consequential, external, destructive, or difficult-to-reverse actions require explicit user approval. The approval UI shows the exact proposed action and arguments. Rejecting an action must stop that operation and be recorded.

### FR-09: Memory and context

Support task context, agent memory, and company/project knowledge as distinct scopes. The user can inspect, edit, clear, or disable persistent memory. Only relevant, bounded context is sent to a provider.

### FR-10: Usage and budget visibility

Record provider-reported token usage where available. Show cost only when a reliable provider price is configured or supplied; label calculations as estimates. Allow per-task and per-run budgets, maximum steps, and concurrency limits. Stop or request confirmation when a configured limit is reached.

### FR-11: Local persistence and portability

Persist companies, provider metadata, agents, projects, tasks, dependencies, messages, executions, approvals, and usage records locally. Version database migrations and provide backup/export and restore. Never put secret values in ordinary database rows or exported company files.

### FR-12: Error handling

Handle invalid credentials, unsupported model IDs, provider-specific errors, rate limits, network loss, timeouts, malformed model output, interrupted executions, and dependency failures. Persist recoverable state and show actionable error messages.

### FR-13: Adaptive UI

Adapt navigation and workspace arrangement to compact phone, medium tablet, and expanded desktop layouts. Provide touch targets, keyboard navigation, pointer support, and accessible non-canvas views.

### FR-14: Platform capability fallback

Secure storage, notifications, files, lifecycle, and window behavior use platform adapters. If a capability is unavailable, explain the limitation and offer a safe alternative.

## 6. Multi-agent execution model

A typical run:

1. User submits a company/project goal.
2. Coordinator proposes a structured plan and identifies required roles.
3. User reviews or edits the plan.
4. Orchestrator creates tasks and dependency edges.
5. Ready tasks are assigned to specialist agents.
6. Independent tasks may run concurrently within configured limits.
7. Each agent receives only the required project context and permitted tools.
8. Outputs are validated and persisted.
9. Dependent tasks become eligible when prerequisites complete.
10. Reviewer checks results; failed or rejected work can be revised within limits.
11. Coordinator aggregates the final report for the user.

The orchestrator, not the language model, is authoritative for task state, permissions, budgets, dependencies, and concurrency. Model output is a proposal and must pass schema and policy validation.

## 7. Provider architecture and user experience

### Provider registry

The app maintains a registry of installed provider adapters. Each adapter declares:
- Supported authentication method.
- Endpoint and base URL behavior.
- Model discovery support, if any.
- Request and response capabilities.
- Streaming support.
- Tool/function calling support.
- Usage metadata support.
- Known limitations.

### User workflow

1. Open Settings → AI Providers.
2. Add a connection and choose an adapter.
3. Enter the API key and any required endpoint settings.
4. Fetch available models when supported, or enter a model ID manually.
5. Test the connection.
6. Save the connection securely.
7. Assign a model to each agent.

The app must not claim arbitrary APIs are supported. A custom endpoint is accepted only by an adapter that implements its protocol. HTTPS is required for remote endpoints; do not silently downgrade to insecure HTTP.

### Credential storage

Use platform secure storage where available. Store only a secret reference in the database. Redact keys from logs, errors, diagnostics, and screenshots. Explain that a secret used by a distributed client cannot be made invulnerable on a compromised device. No shared Astra key is embedded in the application.

### Data disclosure

Before a provider connection is used, explain that prompts and selected context are transmitted to that provider under its own privacy policy and terms. Do not send local data to any provider except as needed for a user-initiated run.

## 8. Initial data model

- **Company:** id, name, description, settings
- **Department:** id, companyId, name
- **ProviderConnection:** id, adapterId, displayName, baseUrl, authType, secretReference
- **ModelProfile:** id, connectionId, modelId, capabilities, defaultParameters
- **Agent:** id, companyId, departmentId, role, instructions, modelProfileId, skills, permissions, status
- **AgentTeam:** id, companyId, coordinatorAgentId, name
- **TeamMember:** teamId, agentId, teamRole
- **Project:** id, companyId, goal, status
- **Task:** id, projectId, parentTaskId, assignedAgentId, title, status, priority
- **TaskDependency:** taskId, dependsOnTaskId
- **AgentMessage:** id, runId, fromAgentId, toAgentId, taskId, messageType, payload, createdAt
- **AgentMemory:** id, agentId, scope, kind, content, timestamps
- **ExecutionRun:** id, projectId, status, startedAt, finishedAt, budget
- **AgentExecution:** id, runId, taskId, agentId, status, timestamps
- **ExecutionEvent:** id, runId, executionId, eventType, payload, createdAt
- **Approval:** id, executionId, action, arguments, status, timestamps
- **UsageRecord:** id, executionId, inputTokens, outputTokens, estimatedCost, currency

All IDs and relationships must be validated. Secrets are not stored in these ordinary records.

## 9. Proposed technology stack

| Concern | Choice |
|---|---|
| Shared app | Flutter / Dart |
| Pixel-art rendering | CustomPainter; evaluate Flame |
| State management | Riverpod |
| Navigation | GoRouter |
| Local database | SQLite + Drift |
| Networking | Dio |
| Provider streaming | Adapter-specific SSE or equivalent |
| Secure credentials | OS-backed secure storage plugin |
| Immutable models | Typed Dart models; code generation where useful |
| Tests | Unit, widget, integration, adapter contract, platform smoke tests |
| CI | GitHub Actions with platform-specific runners |

All dependencies require platform support, maintenance, security, and license review before adoption.

## 10. Security and safety requirements

- Treat all model output and tool arguments as untrusted.
- The orchestrator enforces policy; prompts are not security controls.
- No arbitrary shell execution in the MVP.
- File tools are limited to user-selected paths and validated operations.
- External/destructive actions require approval.
- Bound maximum steps, tokens, cost, concurrency, context size, and retries.
- Detect task cycles and invalid dependency graphs.
- Do not blindly retry non-idempotent operations after ambiguous timeouts.
- Keep audit records without storing unnecessary sensitive prompt content.
- Do not log API credentials or include them in exports.
- Use HTTPS for remote provider endpoints and validate TLS normally.

## 11. MVP acceptance criteria

The MVP is acceptable when:
1. The application launches on a validated target platform.
2. A user can create a company, department, project, and team.
3. A user can create at least three agents with different roles.
4. A user can add their own provider connection and model ID.
5. A connection test succeeds without exposing the saved API key.
6. All agents can work using one shared provider connection and default model; optional overrides are supported when configured.
7. A coordinator delegates a goal to at least two specialist agents.
8. Task handoffs, dependencies, outputs, and execution events are persisted.
9. Independent tasks can run concurrently within a configured limit, or the MVP clearly enforces a sequential limit until concurrency is enabled.
10. A reviewer or user can inspect results before completion.
11. Consequential tool actions pause for explicit approval.
12. Company data survives app restart and can be backed up.
13. Compact and expanded layouts pass widget tests.
14. Each platform is marked supported only after its build and smoke tests pass.

## 12. Open decisions

- Which OpenAI-compatible API features are required for the first adapter?
- Which native provider adapters should follow?
- Which default concurrency and budget limits are safe for the first release?
- Which model capabilities must be declared (streaming, tools, vision, structured output)?
- Which minimum OS versions are supported after validating Flutter and plugin requirements?
- Which memory retrieval approach is appropriate for the first release?

Record material decisions as architecture decision records before implementation.
