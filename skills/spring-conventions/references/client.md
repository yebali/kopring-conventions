# Outbound Client Conventions

**Owns:** Where an outbound HTTP client lives, its timeouts and how it translates failures. **Read when:** Adding or changing a Feign client.

## 1. Hard Rules

| ID | ⚠ | Rule | Detail |
|---|---|---|---|
| CLI-1 |  | A Feign client lives in `<domain>/client/` for one using domain, `<base>/client/` for two or more; one that calls another deployable of the system makes only calls the caller waits on ([SVC-19](service.md#6-cross-domain-access)) | [§2](#2-feign-clients) |
| CLI-2 |  | Feign timeouts come from `Duration` properties; each client translates failures with its `ErrorDecoder`; no raw `FeignException` leaves the client | [§2](#2-feign-clients) |

## 2. Feign clients

*If the project uses OpenFeign.*

**CLI-1** — A Feign client's location follows the number of domains that use it:
- used by a single domain → `<domain>/client/`;
- used across two or more domains → `<base>/client/`;
- use in bootstrap code (e.g. `system/`) does not count as a domain;
- when the using-domain count changes (1 ↔ 2+), the client moves — verified in PR review.

A Feign client interface is an outbound port, so injecting another domain's `<domain>/client/*Client.kt` directly is allowed ([SVC-21](service.md#6-cross-domain-access) does not apply). It is injected by a Facade, a listener or a controller's gate call, never by a Service ([TX-5](transactions.md#3-external-calls-and-compensation)).

A client that calls another deployable of the same system makes only calls the caller waits on — a read (`GET`, or a `POST …/search` read, [CTL-23](controller.md#8-restful-api-design)) or a command whose result the caller returns or whose failure must reach the caller. A state change the caller does not wait for travels over the message broker instead ([SVC-19](service.md#6-cross-domain-access)). A third-party API is outside this limit.

**CLI-2** — A Feign client's connect and read timeouts come from a properties class as `Duration`, never hard-coded. Each client registers an `ErrorDecoder` in its `config/<External>FeignConfig.kt` that maps downstream statuses to the calling domain's named exceptions (`PaymentFeignConfig` → `PaymentErrorDecoder`). No caller ever sees a raw `FeignException`, and once the decoder exists there is no per-call-site `callXOrThrow` wrapper.

Directory structure and examples: [examples](examples/client.md#cli-1--cli-2--feign-client-directory-layout).
