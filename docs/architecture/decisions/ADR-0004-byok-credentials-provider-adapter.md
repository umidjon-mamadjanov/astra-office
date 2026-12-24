# ADR-0004: BYOK credentials and the first provider adapter

- **Status:** Accepted
- **Date:** 2026-12-24

## Context

Astra Office must allow users to connect their own AI accounts without an Astra-hosted backend or shared API key. Provider configuration needs to persist locally, while API credentials must not be written to the ordinary SQLite database.

The first implementation should be narrow and testable. A generic compatibility label must not imply that every provider implements the same protocol.

## Decision

- Persist provider connection metadata and model profile metadata in SQLite.
- Store the API key through a `SecretStore` port backed by `flutter_secure_storage`.
- Persist only an opaque secret reference in the provider connection row.
- Implement one non-streaming OpenAI-compatible `chat/completions` client using an injected `http.Client`.
- Require HTTPS base URLs and retain default TLS certificate validation.
- Normalize common HTTP failures without returning provider response bodies or credentials in user-facing errors.
- Use mock HTTP clients and synthetic credentials for automated tests.
- Require an explicit user action before sending a live provider test request.

## Consequences

- One compatible connection and one model are sufficient for the first provider-backed use case.
- Providers with incompatible authentication or request/response formats require dedicated adapters.
- Model discovery, streaming, tool calling, provider-specific capabilities, and agent routing remain future work.
- Secure storage protects credentials at rest but does not guarantee secrecy on a compromised client device.
- Live provider testing can incur provider usage charges; it is never run automatically on save.
