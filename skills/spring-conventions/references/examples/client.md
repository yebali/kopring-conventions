# Client examples

## CLI-1 · CLI-2 — Feign client directory layout

Directory structure (identical for single-domain and cross-cutting clients):

```
<container>/client/
├── <External>Client.kt              ← @FeignClient interface (outbound port)
├── config/
│   ├── <External>FeignConfig.kt     ← registers the ErrorDecoder (CLI-2); a RequestInterceptor when needed
│   └── <External>ErrorDecoder.kt    ← downstream status → the calling domain's named exception
└── rest/
    ├── *Request.kt
    └── *Response.kt
```

`<container>` = `<domain>` (single-domain usage) or `<base>` (cross-cutting across 2+ domains).

| Client | Using domains | Location |
|---|---|---|
| `PaymentClient` | order (1) | `order/client/` |
| `MemberClient` | order + payment (2) | `<base>/client/` |
| `MemberClient` after payment stops using it | order (1) | moves to `order/client/` |
