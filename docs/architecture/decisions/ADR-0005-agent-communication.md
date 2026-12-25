# ADR-0005: Persisted agent-to-agent communication

- **Status:** Accepted
- **Date:** 2026-12-25

## Context

Agents need a typed, inspectable way to exchange task handoffs, questions, responses, context updates, results, and errors. Messages must remain local-first and be scoped to a company execution run.

## Decision

1. Use the existing `agent_messages` table as the durable message transport.
2. Add an application-level `AgentCommunicationService` for sending, inbox retrieval, and outbox retrieval.
3. Require sender, recipient, and execution run to belong to the same company. If a task is attached, it must also belong to that company.
4. Use a closed message-type enum and JSON object payloads limited to 16 KiB.
5. Keep message delivery append-only. This initial layer does not execute tools, call models, or autonomously run recipient agents; orchestration remains an explicit higher-level responsibility.
6. Limit inbox and outbox reads to 100 messages per request.

## Consequences

- Agent communication is persisted and inspectable.
- Cross-company message injection is rejected at the application boundary.
- Existing coordinator messages remain compatible with the shared table.
- Read receipts, delivery acknowledgements, retries, and streaming are deferred.
