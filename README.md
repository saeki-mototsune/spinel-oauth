# spinel-oauth

Sign-in with OAuth 2.0 providers for [Spinel](https://github.com/matz/spinel),
written in Ruby (module `SpinelOauth`), and `cybertrain generate oauth`, which
puts it into a [CyberTrain](https://github.com/saeki-mototsune/CyberTrain)
application.

This repository holds two packages:

| | `spinel-oauth` | `cybertrain-oauth` |
| --- | --- | --- |
| What it is | a spin package | a Ruby gem |
| What it holds | the flow: state, PKCE, the token and the profile request | the generator |
| Where it runs | compiled into the program | in the `cybertrain` command |

Each provider is a spin package of its own:

| Provider | Package | Email address |
| --- | --- | --- |
| X | [spinel-oauth-x](https://github.com/saeki-mototsune/spinel-oauth-x) | verified, when the account has one |
| Facebook | [spinel-oauth-facebook](https://github.com/saeki-mototsune/spinel-oauth-facebook) | not known to be verified |
| LINE | [spinel-oauth-line](https://github.com/saeki-mototsune/spinel-oauth-line) | not known to be verified |

## In a CyberTrain application

The application needs CyberTrain's own sign-in first (`cybertrain generate
authentication`).

```sh
gem install cybertrain-oauth
cybertrain generate oauth x facebook line
cybertrain spin lock
cybertrain db migrate
```

Then give each provider its client id and secret, and register the callback
URL in the provider's settings:

| Provider | Variables | Callback URL |
| --- | --- | --- |
| X | `X_CLIENT_ID`, `X_CLIENT_SECRET` | `https://app.example.com/auth/x/callback` |
| Facebook | `FACEBOOK_CLIENT_ID` (the App ID), `FACEBOOK_CLIENT_SECRET` (the App Secret) | `.../auth/facebook/callback` |
| LINE | `LINE_CLIENT_ID` (the Channel ID), `LINE_CLIENT_SECRET` (the Channel secret) | `.../auth/line/callback` |

A provider without both values has no button. Outside development, set the
application's `<APP>_BASE_URL` too: the callback URL starts with it.

What a sign-in does:

| The provider's account | |
| --- | --- |
| is linked to a user | signs that user in |
| is not linked, and a signed-in user started | is linked to that user |
| is not linked, with a verified address | makes a user and signs them in |
| is not linked, with no address or one that is not verified | asks for an address and mails a code to it, then as above |
| is not linked, and a user has the address | links nothing: that user signs in as before and links it on `/connections` |
| is not linked, in an `--invite-only` application | is refused |

An address never links an account by itself. Otherwise whoever registers your
address at a provider would sign in as you.

A user made this way has no password. They set one with the password reset's
mail; until then they cannot unlink an account, change their address or delete
themselves, which all ask for the password.

The generator writes ordinary controllers, views, a model, a migration,
dictionaries (English and Japanese) and tests, and they are the application's
to change. Names, pictures and access tokens are not saved;
`OauthController#callback` is where an application that wants them finds them.
To add a provider later, run the generator again with its name: the files it
wrote before stay as they are.

An application with a Content Security Policy that sets `form-action` has to
list the providers' hosts there: the button is a form whose answer redirects.

### Another provider

A provider is a spin package `spinel-oauth-NAME` that defines
`SpinelOauth::<Name>Provider` ([below](#writing-a-provider)), whose
`provider_name` is `NAME`:

```sh
cybertrain generate oauth NAME --package https://github.com/me/spinel-oauth-NAME@v1.0.0
```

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
ruby -I ../CyberTrain -Ilib test_gem/oauth_generator_test.rb
script/generator-e2e sign-up --compiled          # a new application with the generated sign-in
```

[NOTES.md](NOTES.md) lists the compiler's rules the code follows.

## License

MIT, see [LICENSE](LICENSE).
