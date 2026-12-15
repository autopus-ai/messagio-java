# Messagio Java SDK (`msgmcp`)

[설치 안내 · Installation](../README.md)

Executable contract: Java 21, no runtime dependencies. Covers every API-key operation of the
OpenAPI contract through generated code (see Generated operations), plus the hand-written
`MsgmcpClient` (send, preview, get/list/search/summarize/export messages, senders, media,
wallet, pricing, quotes and suppressions) that delegates to it. Explicit public/P5 origins and
caller-owned API key; never follow redirects, and retry only the calls the contract marks safe (see
Retries). Typed compositions, filters, pagination, message results,
wallets and media; remaining structured results are immutable JSON objects.
Responses are bounded, strictly parsed, and credentials/upstream error text never
appear in exceptions. Inputs cannot override URL authority. Tests use a local HTTP
server and verify every route and method without live delivery or payments.

The JAR uses the automatic module name `dev.msgmcp.sdk`.
The separate `PublicOAuthClient` supports pinned
metadata, S256 PKCE, one-use callback completion, identity and logout. XLSX
downloads validate the six canonical documents, ZIP directory and CRC/deflate,
cell shapes, masked recipients, ordering, query windows/filters, row counts and
wallet delta sums, including an actual Go-generated fixture.

```java
import dev.msgmcp.MsgmcpClient;
import dev.msgmcp.Models.*;
import java.util.Map;

var client = new MsgmcpClient(publicOrigin, p5Origin, apiKey);
var input = new Composition(senderId, "+821012341234",
    Classification.TRANSACTIONAL, Mode.NORMAL, MessageType.SMS,
    null, "Hello", Map.of(), null);
var message = client.send(input, persistedIdempotencyKey);
// Persist message.messageId(); delivery_unknown is a state, not a retry signal.
```

## Retries

Retries are on by default and apply only to calls that are safe to repeat. The contract's
`x-msgmcp-retry` on each operation decides, so the SDK never works it out from the method or the
key:

| Call | Class | On a 429, a 5xx or a network failure |
|---|---|---|
| `GET` | `safe` | retried |
| `POST` whose `Idempotency-Key` the server deduplicates | `keyed` | retried with the same key and body bytes |
| any other `POST`, `PUT`, `PATCH`, `DELETE` | `never` | one attempt, whatever the settings say |

- Two retries by default (three attempts), 0-5 allowed. The wait before retry n is uniformly random
  in `[base/2, base]` with `base = min(8 s, 500 ms x 2^(n-1))`.
- `Retry-After` in delta-seconds raises the wait. A wait above 30 s, or past the deadline, is not
  taken: the failure returns at once with its Retry-After. An HTTP-date is ignored.
- A retried call has a total deadline from its first attempt: 60 s by default, 90 s at most. Each
  attempt gets at most what remains. With zero retries the deadline does not apply, so a single
  attempt longer than 90 s needs zero retries.
- A P1 guidance of `retryable: false` stops the retries; `retryable: true` widens nothing, so a
  409 `idempotency_in_progress` returns at once for you to read the state.
- The key is made once per call, the body is encoded once, and every failure reports the key and
  how many attempts the call started.

The idempotency key deduplicates acceptance of a request. It does not make delivery exactly-once.

Set it with `ApiRuntime.builder().maxRetries(n).totalTimeout(d)` or
`new MsgmcpClient(public, p5, key, new RetryOptions(n, d))`, and per call with
`api.withMaxRetries(0)`, a copy that wins. `RetryOptions.NONE` restores one attempt per call.
Interrupting the calling thread wakes a wait at once with kind `ABORTED` and keeps the interrupt flag.

The paths outside the generated operations (`MsgmcpClient.get` through the legacy `Transport`) send
one attempt, and `Member*Api` uses `MemberTransport`. A custom `HttpExchange` that overrides only
`send(Request, int)` may run an attempt longer than its share; a new attempt still starts only inside
the deadline. A 15-argument `new ApiOperation(...)` still compiles and means `never`; a record pattern
over its 15 components needs the 16th, and `equals` and `toString` now include `retry`.

## Generated operations

Every operation of the Messagio OpenAPI specification is generated into `src/main/java/dev/msgmcp/sdk/generated`:
one public `<Family>Api` per family (methods named by `x-msgmcp-sdk-name`), one record per
contract object type in `generated.model` (`fromJson`/`toJson`; required members, JSON types,
enum values and unions are checked, members a newer server adds are ignored) and the
`MsgmcpApi` facade. The method table is generated too:
[`METHODS.md`](../src/main/java/dev/msgmcp/sdk/generated/METHODS.md) (continued in `METHODS_2.md`).

```java
import dev.msgmcp.ApiRuntime;
import dev.msgmcp.sdk.generated.MsgmcpApi;

var api = new MsgmcpApi(ApiRuntime.builder().publicOrigin(publicOrigin).p5Origin(p5Origin)
    .apiKey(apiKey).workspaceId(workspaceId).build());
var endpoints = api.webhooks().listEndpoints();
```

Generated code calls only the hand-written runtime core in `dev.msgmcp` (`ApiRuntime`,
`ApiBase`, `ApiOperation`, `Wire`, `Multipart`, `HttpExchange`): explicit origins, the
client-bound workspace, per-segment path escaping, a canonical JSON encoder (no case-colliding
keys), the Idempotency-Key (required from the caller, or optional and generated; see below), per-operation response caps, strict JSON
(duplicate keys, depth and token caps), the retry rule and no redirect. `MsgmcpClient` keeps its
method names and typed results but delegates every contract route to the generated
operations (`client.api()` exposes them), including the monthly metrics window and the
newest-first search order.

`MsgmcpException` keeps the kind, status and code and now also the bounded identifiers the
server stated: `requestId()`, `reason()` (the `send_auth_required` reason, the foreign-access
reason), `envelope()` (`p1`, `p2`, `error_string`; the flat `{"error":"foreign_access_denied"}`
envelope reports its code), `retryAfter()` and, for protocol failures, `detail()`.
`PostApprovalPendingException.replayed()` states whether the hold was replayed.

### Idempotency keys

Message sends and the other keyed writes (SMS, 알림톡, RCS, reservations, contacts, billing)
still require a caller-persisted `idempotencyKey` (1-128 visible ASCII); a call without one is
refused before anything is sent. The customer email writes (`emails().send`, `batch`,
`update`, `cancel`, `domains().create`, `suppressions().create`, `templates().create`,
`createVersion`, `test`) take it as optional, as Resend does: each has an overload without the
key, and the full overload accepts `null`.

- A supplied key (1-256 visible ASCII) is sent verbatim; a longer or invalid one is refused
  before sending.
- An omitted key becomes one random UUID v4 generated for that call, and every attempt repeats it.
- `MsgmcpException.idempotencyKey()` reports the key a failed call sent (supplied or
  generated; null when it sent none). After an ambiguous failure (a network error, a 5xx),
  call again with that key: the server replays the first answer (`Idempotent-Replayed: true`)
  instead of sending twice. To know the key before the call, supply your own.

The hand-written `MsgmcpClient` methods (the reference inventory the other server SDKs match):

| Java method | Authority | Method/path |
|---|---|---|
| send | P5 | POST /v1/messages |
| preview | P5 | POST /v1/messages/preview |
| getMessage | P5 | GET /v1/messages/{id} |
| listMessages | P5 | GET /v1/messages |
| searchMessages | P5 | GET /v1/messages/search |
| summarizeMessages | P5 | GET /v1/messages/summary |
| messageMetrics | P5 | GET /v1/messages/metrics |
| exportMessages | P5 | GET /v1/messages/export |
| createMedia | P5 | POST /v1/media |
| getMedia | P5 | GET /v1/media/{id} |
| listSenders | public | GET /v1/senders |
| listSuppressions | public | GET /v1/suppressions |
| getWalletBalance | public | GET /v1/wallet/balance |
| getCurrentPricing | public | GET /v1/pricing/rates |
| exportWalletEntries | public | GET /v1/wallet/entries/export |
| createQuote | public | POST /v1/pricing/quotes |
| listWalletEntries | public | GET /v1/wallet/entries |

Page queries expose server cursors; callers explicitly request subsequent pages.
Message queries use `after_id`; sender/suppression queries use `cursor`. Search
windows are at most 31 days. HTTP is allowed only for literal loopback origins or
localhost. HTTPS uses the JDK default certificate/hostname validation. Public and
P5 origins are separate: tests run two servers and assert the destination of every
operation. Origins cannot contain credentials, paths, query strings, or fragments.

`createQuote(new QuoteInput("message.sms", 100), persistedKey)` accepts SMS/LMS
only and quantity1–1,000,000. It checks requested product/quantity, exact positive
KRW scale2 multiplication and the replay flag.
Creation does not debit the wallet; an interrupted response never triggers a
hidden retry. `listWalletEntries(new WalletEntriesQuery(50, cursor))` preserves
signed ledger amounts and the next cursor. Wallet cursors are base64url up
to512characters; limit is1–100. Separate pages and balance calls are not an atomic
snapshot. Both methods use the public customer API, never member funding/refund
or operator authority.

Calls have a 10-second connection timeout and 30-second overall deadline. Thread
interruption cancels the pending HTTP request and preserves the interrupt flag.
JSON is limited to 64 KiB (OAuth 16 KiB), exports to 8 MiB compressed and 32 MiB
expanded. OAuth requests use a 10-second overall deadline. Redirects,
encoded bodies, duplicate JSON fields, invalid UTF-8 and non-integral numbers are
rejected. Exceptions expose only a fixed kind and status, with no upstream body,
URL, credential or original throwable. After any ambiguous mutation error,
reconcile using the persisted idempotency key; creating a new key can duplicate
an effect. The client performs no application retries.

Initial validation failed compilation before `MsgmcpClient` existed. The current
JDK21 build passes `-Xlint:all -Werror`; the local HTTP test covers all16 operation
mappings, destination authorities, bearer and
idempotency headers, multipart media, pagination, UNKNOWN/503 with one attempt, redaction,
redirect refusal, malformed/oversized JSON, invalid exports and interruption.
These are SDK boundary fixtures, not evidence of real provider delivery or a
production deployment. Structured page rows/current pricing/summary use immutable
JSON maps. Java methods are synchronous, with cancellation through interruption;
this is the deliberate language-specific difference from TypeScript promises.

OAuth usage:

```java
var oauth = new dev.msgmcp.PublicOAuthClient(new dev.msgmcp.OAuthConfiguration(
    publicOrigin, issuer, consentEndpoint, clientId,
    "dev.example:/callback", "messages:read", "urn:msgmcp:api"));
var attempt = oauth.beginAuthorization();
// Open attempt.authorizationURL() using your application browser integration.
var completion = attempt.complete(callbackURL);
if (completion.status().equals("authorized")) {
    var identity = completion.session().getIdentity();
    completion.session().logout();
}
```

The SDK never launches a browser, stores tokens, refreshes automatically or exposes
raw tokens. A bad callback leaves the attempt usable; a valid callback consumes it
before token exchange, even if exchange returns an error. Denial and cancellation
also consume the attempt. Logout clears local tokens before contacting the server.
OAuth tests cover callback authority/state/duplicate parameters, denial/cancel,
metadata mismatch, canonical token encoding, the RFC 7636 S256 example, identity,
logout, and single-use behavior following an ambiguous token exchange.

Webhook signature verification:

```java
import dev.msgmcp.WebhookSignature;

// rawBody is the request body exactly as received, never re-serialised JSON.
boolean authentic = WebhookSignature.verify(rawBody,
    signatureHeader, timestampHeader, endpointSecret);
if (!authentic) { /* refuse the delivery */ }
```

The signed content is `<Msgmcp-Timestamp>.<raw body>`, HMAC-SHA256 keyed by the
UTF-8 bytes of the whole `whsec_` secret. `Msgmcp-Signature` may carry several
comma-separated `v1=<lowercase hex>` entries; any matching v1 entry is accepted and
other versions are ignored. Everything that arrived with the request is untrusted,
so `verify` answers `false` and never throws for it: a missing, oversized or
malformed signature header, no well-formed v1 entry, a malformed timestamp, a stale
or future timestamp (outside 300 seconds by default; overloads take a `Duration`
with an `Instant` or `Clock`) and a mismatch. Only caller misuse throws
`MsgmcpException` of kind `VALIDATION`: a null or malformed secret, a null payload,
a negative tolerance or a null clock. The TypeScript SDK draws the same line.
Endpoints are managed through `memberClient.webhooks()`; the secret is returned
only by `createWebhookEndpoint` and `rotateWebhookSecret`.

## CRM event ingest

`CrmIngestApi` writes track, identify and batch calls from a customer backend with a
secret ingest key (`msk_ev_<id>.<secret>`), per the CRM ingest contract.
The routes are write-only and need CRM ingest support. Items are checked locally in the
contract's precedence order (a refused single call throws VALIDATION with the contract
code); event ids and timestamps are minted when null and returned. `batch` cuts requests
at 500 items / 512 KB, maps refusals to caller indexes, and on a request-level failure
stops and returns the remaining indexes as `unsent` with the error. Retries are off by
default; `new CrmIngestApi(origin, key, maxRetries)` (0-10) retries 429, 5xx and network
failures with the contract backoff, which is safe because ingest deduplicates on event id.
`IdentityTokens.sign(externalId, workspaceId, ttl, secret, kid)` emits the canonical HS256
token a device presents with a publishable key. Both pass the shared
CRM test vectors (CrmVectorsTest).

```java
var crm = new CrmIngestApi(publicOrigin, eventKey);
var sent = crm.track(CrmIngestModels.Track.of("order.completed", "user-42")
    .withProperties(Map.of("total", 39000)));
// Persist sent.eventId() if the event may be resent; a resend is counted as duplicate.
```

## Beta: member client

`MsgmcpMemberClient` and its `Member*Api` families call the console's workspace-management routes with a
member session instead of an API key. They are **beta**: they may change before 1.0 and are not
covered by the semver stability promise. The API-key operations (messages, email, push, CRM
ingest, webhooks) are the stable public surface.

`MsgmcpMemberClient`와 `Member*Api` 묶음는 API 키가 아니라 콘솔 멤버 세션으로 워크스페이스 관리
경로를 부릅니다. **베타**이므로 1.0 전에 바뀔 수 있고 SemVer 호환 약속에 포함되지 않습니다. 안정
공개 범위는 API 키 기능(메시지, 이메일, 푸시, CRM 수집, 웹훅)입니다.

## License

Apache License 2.0; see `LICENSE`. Copyright 2026 주식회사 메시지오 (Messagio Inc.).
