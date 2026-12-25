# spinel-oauth

Sign-in with OAuth 2.0 providers for [Spinel](https://github.com/matz/spinel),
written in Ruby (module `SpinelOauth`): the flow, with state, PKCE, the token
and the profile request. It is a spin package, compiled into the program. In a
[CyberTrain](https://github.com/saeki-mototsune/CyberTrain) application,
[cybertrain-oauth](https://github.com/saeki-mototsune/cybertrain-oauth) puts it
to use.

Each provider is a spin package of its own:

| Provider | Package | Email address |
| --- | --- | --- |
| X | [spinel-oauth-x](https://github.com/saeki-mototsune/spinel-oauth-x) | verified, when the account has one |
| Facebook | [spinel-oauth-facebook](https://github.com/saeki-mototsune/spinel-oauth-facebook) | not known to be verified |
| LINE | [spinel-oauth-line](https://github.com/saeki-mototsune/spinel-oauth-line) | not known to be verified |

## In a CyberTrain application

[cybertrain-oauth](https://github.com/saeki-mototsune/cybertrain-oauth) puts this
library to use: an application that depends on it has `cybertrain generate
oauth`, which writes the buttons, the callback and the rest into the
application.

## The library

```toml
[dependencies]
spinel-oauth = { git = "https://github.com/saeki-mototsune/spinel-oauth", ref = "v0.1.0" }
spinel-oauth-x = { git = "https://github.com/saeki-mototsune/spinel-oauth-x", ref = "v0.1.0" }
```

The library opens no connection: a program subclasses `Transport` over the
HTTP client it has, with a timeout, over TLS, without following redirects.

```ruby
require "spinel-oauth-x"

class MyTransport < SpinelOauth::Transport
  # request_verb, request_url, request_form_body, request_header_map
  def perform_oauth_request(request)
    # ...
    SpinelOauth::HttpAnswer.new(status, body)
  end
end

client = SpinelOauth::Client.new(SpinelOauth::XProvider.new(client_id, client_secret), MyTransport.new)

# The button: keep the attempt in an encrypted session, send the browser away.
attempt = client.start_attempt("", Time.now.to_i)
session[:oauth] = attempt.attempt_text
redirect_to client.authorize_url_for(attempt, callback_url)

# The callback.
attempt = SpinelOauth::Attempt.from_text(session.delete(:oauth).to_s)
query = SpinelOauth::CallbackQuery.new(params[:code].to_s, params[:state].to_s, params[:error].to_s)
grant = client.finish(attempt, "", callback_url, query, Time.now.to_i)
grant.grant_profile.profile_uid # what identifies the account, with the provider's name
```

`start_attempt` and `finish` take the signed-in user's id, `""` for a visitor:
an attempt is finished only by who started it, within ten minutes, at the
provider it was started for. `finish` raises `SpinelOauth::Error`, whose
`oauth_error_kind` is `denied`, `mismatch`, `expired`, `network` or
`provider`. Its message is for the log and holds no secret, code or token.

| `Profile` | |
| --- | --- |
| `profile_uid` | the account's id at the provider |
| `profile_name`, `profile_image_url` | `""` when not given |
| `profile_email`, `profile_email_verified?` | an address, and whether the provider says it is the person's |

### Writing a provider

```ruby
require "spinel-oauth"

module SpinelOauth
  class ExampleProvider < Provider
    def provider_name = "example"
    def provider_label = "Example"
    def authorize_endpoint = "https://example.com/oauth/authorize"
    def token_endpoint = "https://example.com/oauth/token"
    def profile_endpoint = "https://api.example.com/me"
    def scope_text = "profile email"

    def read_profile(document)
      # Each String in a local first: NOTES.md rule 58.
      uid = document.field_text("id")
      full_name = document.field_text("name")
      email = document.field_text("email")
      Profile.new(uid, full_name, email, false, "")
    end
  end
end
```

`token_request`, `profile_request` and `uses_pkce?` can be overridden where the
provider differs from RFC 6749 and RFC 7636. Say that an address is verified
only when the provider's documentation does.

`require "spinel-oauth/testing"` gives tests a `FakeTransport`, which answers
what it is told to, and a `TestProvider`.

## Development

```sh
script/check-standalone                          # the library requires nothing outside it
ruby -I. test/client.rb                          # under Ruby
spin test                                        # under Spinel
```

[NOTES.md](NOTES.md) lists the compiler's rules the code follows.

## License

MIT, see [LICENSE](LICENSE).
