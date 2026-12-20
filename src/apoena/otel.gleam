//// OpenTelemetry server spans for wisp handlers. The SDK reads its settings
//// from the standard OTEL_* environment variables (OTEL_TRACES_EXPORTER,
//// OTEL_EXPORTER_OTLP_ENDPOINT, OTEL_EXPORTER_OTLP_HEADERS, OTEL_SERVICE_NAME).

import gleam/http
import glotel/span.{type SpanContext}
import glotel/span_kind
import wisp.{type Request, type Response}

type Crash

/// Runs `handler` inside a server span named `METHOD route`. Pass a route
/// template such as `/api/shared/{token}`, never the raw path: a path can
/// carry a secret, and every id would become its own span name.
///
/// A response of 500 or above marks the span as an error. A crash is
/// recorded on the span with its stack trace, then raised again, so call
/// `trace` inside `wisp.rescue_crashes`.
pub fn trace(
  req: Request,
  route: String,
  handler: fn() -> Response,
) -> Response {
  let method = http.method_to_string(req.method)
  let outcome = {
    use span_ctx <- span.new_of_kind(span_kind.Server, method <> " " <> route, [
      #("http.request.method", method),
      #("http.route", route),
    ])
    case run(handler, span_ctx) {
      Ok(response) -> {
        let _ =
          set_int_attribute(
            span_ctx,
            "http.response.status_code",
            response.status,
          )
        case response.status >= 500 {
          True -> span.set_error(span_ctx)
          False -> Nil
        }
        Ok(response)
      }
      Error(crash) -> {
        span.set_error(span_ctx)
        Error(crash)
      }
    }
  }
  // Raised after the span callback returns, so the span is already ended.
  case outcome {
    Ok(response) -> response
    Error(crash) -> reraise(crash)
  }
}

@external(erlang, "apoena_otel_ffi", "run")
fn run(handler: fn() -> Response, span: SpanContext) -> Result(Response, Crash)

@external(erlang, "apoena_otel_ffi", "reraise")
fn reraise(crash: Crash) -> a

@external(erlang, "otel_span", "set_attribute")
fn set_int_attribute(span: SpanContext, key: String, value: Int) -> Bool
