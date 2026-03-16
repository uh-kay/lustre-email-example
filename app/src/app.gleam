import envoy
import gleam/http
import gleam/http/request
import gleam/httpc
import gleam/int
import gleam/io
import gleam/json
import gleam/list
import gleam/result
import gleam/string
import lustre/element
import lustre/element/html

type MailError {
  MissingApiUrl
  MissingApiKey
  TransportError(httpc.HttpError)
  UnexpectedResponse(status: Int, body: String)
}

type Recipient {
  Recipient(email: String)
}

fn recipient_to_json(recipient: Recipient) -> json.Json {
  let Recipient(email:) = recipient
  json.object([
    #("email", json.string(email)),
  ])
}

pub fn main() -> Nil {
  let result = {
    let recipients = [Recipient(email: "contact@uhkay.com")]
    let sender = "lucy@example.com"
    let sender_name = "Lucy"
    let email_subject = "Gleam Club Invitation"
    let html_body =
      email_template("You met me at a very gleamy time of my life.")
    let text_body = "You met me at a very gleamy time of my life."

    send_email(
      recipients:,
      sender:,
      sender_name:,
      email_subject:,
      html_body:,
      text_body:,
    )
  }

  case result {
    Ok(_) -> io.println("Email sent!")
    Error(err) -> handle_error(err)
  }
}

fn send_email(
  recipients recipients: List(Recipient),
  sender sender: String,
  sender_name sender_name: String,
  email_subject subject: String,
  html_body html_body: String,
  text_body text_body: String,
) -> Result(Nil, MailError) {
  use url <- result.try(
    envoy.get("MAILTRAP_API_URL") |> result.replace_error(MissingApiUrl),
  )

  use api_key <- result.try(
    envoy.get("MAILTRAP_API_KEY") |> result.replace_error(MissingApiKey),
  )

  let assert Ok(base_request) = request.to(url)

  let email_header = [
    #(
      "from",
      json.object([
        #("email", json.string(sender)),
        #("name", json.string(sender_name)),
      ]),
    ),
    #("to", json.array(recipients, recipient_to_json)),
    #("subject", json.string(subject)),
  ]
  let email_body = [
    #("html", json.string(html_body)),
    #("text", json.string(text_body)),
  ]
  let payload =
    list.append(email_header, email_body) |> json.object |> json.to_string

  let req =
    base_request
    |> request.set_method(http.Post)
    |> request.set_header("Authorization", "Bearer " <> api_key)
    |> request.set_header("Content-Type", "application/json")
    |> request.set_body(payload)

  use res <- result.try(httpc.send(req) |> result.map_error(TransportError))

  case res.status >= 200 && res.status < 300 {
    True -> Ok(Nil)
    False -> Error(UnexpectedResponse(res.status, res.body))
  }
}

fn email_template(message) {
  html.p([], [html.text(message)])
  |> element.to_string
}

fn handle_error(err: MailError) {
  case err {
    MissingApiUrl -> io.println_error("Missing API url!")
    MissingApiKey -> io.println_error("Missing API key!")
    TransportError(err) ->
      // in production you'd want to not using string.inspect()
      io.println_error("Fail to send request. Error: " <> string.inspect(err))
    UnexpectedResponse(status:, body:) ->
      io.println_error(
        "Mailtrap error: status: " <> int.to_string(status) <> " body: " <> body,
      )
  }
}
