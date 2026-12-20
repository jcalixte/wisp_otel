import gleam/http
import gleeunit
import wisp
import wisp/simulate
import wisp_otel

pub fn main() -> Nil {
  gleeunit.main()
}

pub fn crash_in_traced_handler_is_still_rescued_test() {
  let response = {
    use <- wisp.rescue_crashes
    use <- wisp_otel.trace(simulate.request(http.Get, "/boom"), "/boom")
    panic as "boom"
  }
  assert response.status == 500
}

pub fn server_error_response_is_passed_through_test() {
  let response = {
    use <- wisp_otel.trace(simulate.request(http.Get, "/api/down"), "/api/down")
    wisp.response(503) |> wisp.string_body("down")
  }
  assert response.status == 503
  assert response.body == wisp.Text("down")
}

pub fn response_is_passed_through_test() {
  let response = {
    use <- wisp_otel.trace(
      simulate.request(http.Post, "/api/items"),
      "/api/items",
    )
    wisp.created()
  }
  assert response.status == 201
}
