# Astra Office — Product & Technical Specification

- **Document status:** Initial baseline
- **Product:** Astra Office
- **Repository:** `umidjon-mamadjanov/astra-office`
- **License:** Apache License 2.0
- **Application model:** Local-first, cloud-AI-enabled cross-platform client

## 1. Product summary

Astra Office is a cross-platform application in which an individual can create a virtual company, configure AI agents as employees, organize them into departments, assign work, and monitor execution in a 2D pixel-art office.

The office is a visualization and control surface. An animated character must reflect real application state; animation alone must never be presented as proof that an agent completed work.

## 2. Goals

1. Make multi-agent workflows understandable to non-specialist users.
2. Provide a customizable virtual company rather than a fixed chatbot interface.
3. Support user-selected cloud AI providers through replaceable adapters.
4. Keep company data on the user's device by default.
5. Avoid requiring an Astra-operated backend for the first usable release.
6. Build one shared Flutter/Dart application for Android, iOS, Windows, Linux, and macOS.
7. Adapt navigation and interaction to phone, tablet, and desktop form factors without forking business logic.

## 3. Non-goals for the MVP

- Hosted multi-user collaboration or real-time cross-device synchronization.
- An Astra-managed AI proxy or shared API-key service.
- Autonomous unrestricted access to the user's operating system.
- Unattended purchases, payments, publishing, messaging, or destructive actions.
- A marketplace for third-party agents.
- Guaranteed background execution while a mobile application is suspended.
- Web deployment in the initial platform commitment.

These items require separate product, security, and infrastructure decisions. Web can be evaluated later as a separate target with its own browser capability and persistence constraints.

## 4. Target users and primary use cases

### Target users

- Individuals organizing personal projects.
- Developers coordinating coding and testing tasks.
- Small teams experimenting with AI-assisted workflows.
- Educators and learners building structured project teams.

### Primary use cases

- Create a company and define its name, description, and industry.
- Add departments such as Development, Design, Research, Marketing, and QA.
- Create or customize an agent with a role, instructions, model, and permissions.
- Submit a project goal and convert it into explicit tasks.
- Assign tasks to agents and inspect their progress.
- Review outputs and approve or reject proposed actions.
- Inspect execution history, errors, and estimated provider usage.

## 5. Functional requirements

### FR-01: Company setup

The user can create, rename, edit, and delete a local company. A company has a unique local identifier, profile, settings, departments, agents, and projects.

### FR-02: Office visualization

The application displays a 2D pixel-art office. The initial scene includes a small set of rooms and workstations. Users can select an agent to inspect its profile and current task. An accessible list-based view must expose the same essential information without requiring interaction with the animated scene.

### FR-03: Agent management

The user can create, edit, duplicate, disable, and delete agents. An agent configuration includes name, avatar, role, department, instructions/personality, selected provider and model, skills/capabilities, allowed tools and permissions, memory settings, and enabled/disabled state.

### FR-04: Task management

Tasks include title, description, status, priority, assigned agent, timestamps, optional dependencies, and output references. Initial statuses are `draft`, `pending`, `assigned`, `running`, `needs_review`, `completed`, `failed`, and `cancelled`.

### FR-05: Orchestration

The orchestration layer can create a task plan, assign tasks, pass only necessary context, record events, and collect outputs. The MVP favors deterministic, inspectable sequential workflows. Parallel execution is a later enhancement.

### FR-06: Human approval

The application must pause for user approval before any action classified as consequential, external, destructive, or difficult to reverse. Users can inspect the proposed action and its arguments before approving it.

### FR-07: Provider configuration

Users can configure their own supported cloud provider credentials and select a model per agent. Provider implementations must conform to a common interface. The first release may ship with one provider adapter; additional adapters can follow.

### FR-08: Usage visibility

Where provider responses expose usage information, the application records token counts and estimated cost. Estimates must be labelled as estimates and must not be shown when source data is unavailable.

### FR-09: Local persistence

Company, agent, project, task, event, and memory metadata are stored locally. Database migrations must be versioned. Users must be able to export and back up their local data.

### FR-10: Error handling

Network failures, rate limits, invalid credentials, unsupported models, malformed responses, and interrupted tasks must produce understandable errors and a recoverable task state.

### FR-11: Adaptive cross-platform UI

The app adapts navigation, panel arrangement, input behavior, and office controls to compact, medium, and expanded layouts. Essential workflows must be available on every supported target, even if the interaction pattern differs.

### FR-12: Platform capability fallback

When a platform does not support a capability (for example, a particular background task or native notification behavior), the application explains the limitation and provides a safe alternative.

## 6. Non-functional requirements

- **Privacy:** Local data is not uploaded to Astra infrastructure by default.
- **Security:** Secrets are excluded from source control and protected using platform secure storage where available. Client-side storage is not a guarantee against a compromised device.
- **Reliability:** Task transitions and execution events are persisted so interrupted work can be diagnosed.
- **Accessibility:** Important controls have semantic labels, keyboard navigation where applicable, and readable contrast. The office scene has a non-animated accessible alternative.
- **Performance:** The office scene should remain responsive on supported target devices; rendering performance must be profiled before optimization decisions.
- **Maintainability:** Provider integrations, persistence, orchestration, and presentation are separated behind interfaces.
- **Portability:** Shared business logic is written in Dart; platform-specific functionality is isolated behind capability adapters.
- **Responsive design:** Compact phone, medium tablet, and expanded desktop layouts are explicitly tested.

## 7. Proposed technology stack

| Concern | Initial choice |
|---|---|
| Cross-platform application | Flutter / Dart |
| Pixel-art scene | Flutter CustomPainter; evaluate Flame when needed |
| State management | Riverpod |
| Routing | GoRouter |
| Persistence | SQLite + Drift |
| HTTP | Dio |
| Streaming | Provider-specific streaming adapter (SSE or equivalent) |
| Secret storage | OS-backed secure storage plugin, validated per platform |
| Platform integration | Flutter plugins and narrow native adapters where needed |
| Data models | Immutable typed models; code generation where useful |
| Testing | Dart unit tests, widget tests, integration tests, platform smoke tests |
| CI | GitHub Actions with platform-specific runners |

Dependencies must be reviewed for maintenance, platform support, security, and license compatibility before adoption.

## 8. Data model — initial entities

- **Company:** id, name, description, createdAt, settings
- **Department:** id, companyId, name, description
- **Agent:** id, companyId, departmentId, name, role, instructions, providerId, modelId, status, permissions
- **AgentMemory:** id, agentId, kind, content, createdAt, updatedAt
- **Project:** id, companyId, name, goal, status
- **Task:** id, projectId, assignedAgentId, title, description, status, priority, timestamps
- **TaskDependency:** taskId, dependsOnTaskId
- **Execution:** id, taskId, agentId, status, startedAt, finishedAt, errorSummary
- **ExecutionEvent:** id, executionId, eventType, payload, createdAt
- **ProviderConfig:** id, providerType, displayName, modelDefaults, secretReference
- **UsageRecord:** id, executionId, inputTokens, outputTokens, estimatedCost, currency

Sensitive credentials must not be stored as plain text in ordinary database records. `secretReference` points to a secure-storage entry, not to the secret itself.

## 9. AI execution and safety model

1. The user submits a goal.
2. The planner proposes a task breakdown.
3. The user can inspect and edit the plan.
4. The orchestrator assigns approved tasks to agents.
5. An agent receives a bounded context and a defined set of capabilities.
6. Tool requests are validated against permissions.
7. Consequential actions are paused for human approval.
8. Outputs and execution events are stored locally.
9. A reviewer or the user checks the result before completion.

AI output is untrusted input. Never execute generated shell commands, scripts, SQL, or file operations merely because a model proposed them. Tool adapters must validate arguments, enforce scope limits, and require approval when appropriate.

## 10. Credential and privacy requirements

- Users provide their own provider credentials (BYOK).
- Credentials must never appear in logs, analytics, crash reports, screenshots, or committed files.
- Use platform secure storage where available; explain that client-side secrets cannot be guaranteed against a sufficiently privileged or compromised device.
- Do not embed a shared Astra API key in distributed builds.
- Clearly disclose which task context is sent to the selected cloud provider.
- Provide a way to remove provider credentials and delete local company data.
- Do not transmit local company data to any service except the provider requests explicitly initiated by the user.

## 11. Platform requirements and validation

Initial targets are Android, iOS, Windows, Linux, and macOS. One Flutter codebase is used, with platform-specific adapters and packaging workflows.

| Target | Primary UX | Required validation |
|---|---|---|
| Android | Touch-first | App lifecycle, secure storage, permissions, APK/AAB build |
| iOS | Touch-first | Keychain, sandbox, lifecycle, signing and device build |
| Windows | Keyboard/pointer | Window sizing, file dialogs, credential storage, installer |
| Linux | Keyboard/pointer | Distribution packaging, file access, secret-service availability |
| macOS | Keyboard/pointer | Keychain, sandbox, signing/notarization and app bundle |

The project must not claim full release readiness for a platform until its build and smoke tests pass. iOS builds require Apple's toolchain on macOS. Background execution is subject to each operating system's restrictions; mobile agents are not guaranteed to run continuously while the app is suspended.

## 12. MVP acceptance criteria

The MVP is acceptable when a user can:
1. Install and launch the application on a validated supported development platform.
2. Create a company and at least one department.
3. Create and configure three agents.
4. Connect one supported cloud AI provider using their own credentials.
5. Create a project and submit a task.
6. Run a bounded agent workflow and see real execution status in the office.
7. Review and approve a proposed consequential action before it runs.
8. Inspect task outputs and execution history.
9. Close and reopen the application without losing persisted company data.
10. Run automated unit and widget tests in CI.
11. Pass compact and expanded layout tests.
12. Build and smoke-test each platform before marking that platform as supported for release.

## 13. Open questions

- Which cloud provider should be the first supported integration?
- Which minimum OS versions should be declared after validating the selected Flutter release?
- Which pixel-art asset style and dimensions will be used?
- Should long-term memory begin as user-curated notes before semantic retrieval is introduced?
- Which export format should be supported first?
- Which native plugins meet the security, maintenance, and license requirements on all target platforms?

These decisions should be recorded before implementation reaches the affected module.
