# apoena_otel

[![Package Version](https://img.shields.io/hexpm/v/apoena_otel)](https://hex.pm/packages/apoena_otel)
[![Hex Docs](https://img.shields.io/badge/hex-docs-ffaff3)](https://hexdocs.pm/apoena_otel/)

OpenTelemetry server spans for [wisp](https://hexdocs.pm/wisp/) handlers on
Erlang. `trace` wraps a request in a span named `METHOD route`, with the
method, the route and the response status as attributes. A response of 500
or above marks the span as an error. When the handler crashes, the span
records the exception with its stack trace, ends, and the crash is raised
again for `wisp.rescue_crashes` to turn into a 500.

It is built on [glotel](https://hexdocs.pm/glotel/) and the OpenTelemetry
Erlang SDK, which export the spans over OTLP.

```sh
gleam add apoena_otel
```

Your app must start the SDK. Add this to its `gleam.toml`:

```toml
[erlang]
extra_applications = ["opentelemetry_exporter", "opentelemetry"]
```

## Usage

```gleam
import apoena/otel
import wisp.{type Request, type Response}

pub fn handle(req: Request) -> Response {
  use <- wisp.log_request(req)
  use <- wisp.rescue_crashes
  use <- trace(req)
  case wisp.path_segments(req) {
    ["api", "health"] -> wisp.ok()
    ["api", "items"] -> list_items(req)
    ["api", "items", id] -> show_item(req, id)
    ["api", "shared", token] -> shared(req, token)
    _ -> serve_spa(req)
  }
}

// Only the API is traced. The health check is polled every few seconds and
// static files would drown the API spans.
fn trace(req: Request, handler: fn() -> Response) -> Response {
  case wisp.path_segments(req) {
    ["api", "health"] -> handler()
    ["api", ..] as segments -> otel.trace(req, route(segments), handler)
    _ -> handler()
  }
}

pub fn route(segments: List(String)) -> String {
  case segments {
    ["api", "items"] -> "/api/items"
    ["api", "items", _] -> "/api/items/{id}"
    ["api", "shared", _] -> "/api/shared/{token}"
    _ -> "unmatched"
  }
}
```

Write the route template by hand, one case per route of your router. Never
pass the raw path: a share token in the path would end up in your tracing
backend, and every id would become its own span name. A test per variable
route keeps the template honest:

```gleam
pub fn share_token_stays_out_of_route_test() {
  assert route(["api", "shared", "s3cr3t"]) == "/api/shared/{token}"
}
```

## Configuration

The SDK reads the standard environment variables:

| Variable | Example |
| --- | --- |
| `OTEL_SERVICE_NAME` | `my-app` |
| `OTEL_TRACES_EXPORTER` | `otlp` to export, `none` to turn tracing off |
| `OTEL_EXPORTER_OTLP_ENDPOINT` | `https://observe.example.com/api/default` |
| `OTEL_EXPORTER_OTLP_HEADERS` | `Authorization=Basic dXNlcjp0b2tlbg==` |

Write the header with a literal space after `Basic`. The Erlang SDK does
not URL-decode `OTEL_EXPORTER_OTLP_HEADERS`, so `Basic%20dXNlcjp0b2tlbg==`
is sent as is and the backend answers 401.

With `OTEL_TRACES_EXPORTER=none`, `trace` still runs the handler and
returns its response; no span leaves the app.

## Testing

```sh
gleam test
```
