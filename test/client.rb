# The flow, from the button to the profile, and each way it stops.
require "spinel-oauth/testing"
require_relative "support/check"

NOW = 1_800_000_000
BACK = "https://app.example/auth/test/callback"

def answered(transport)
  transport.queue_answer(200, "{\"access_token\":\"tok-1\",\"token_type\":\"bearer\"}")
  transport.queue_answer(200, "{\"id\":7,\"name\":\"Ann\",\"email\":\"ann@example.com\",\"email_status\":\"verified\"}")
  nil
end

def client_over(transport)
  SpinelOauth::Client.new(SpinelOauth::TestProvider.new("cid", "s3cret"), transport)
end

# The error finish raises, as "kind: message"; "" when it raises none.
def refusal(client, attempt, owner, query, now)
  client.finish(attempt, owner, BACK, query, now)
  ""
rescue SpinelOauth::Error => e
  "#{e.oauth_error_kind}: #{e.message}"
end

def good_query(attempt)
  SpinelOauth::CallbackQuery.new("code-1", attempt.attempt_state, "")
end

SpinelOauthTest.test "the authorize URL carries the state and the S256 challenge" do
  client = client_over(SpinelOauth::FakeTransport.new)
  attempt = SpinelOauth::Attempt.new("test", "st", "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk", "", NOW)
  assert_equal(
    "https://provider.example/authorize?response_type=code&client_id=cid" \
    "&redirect_uri=https%3A%2F%2Fapp.example%2Fauth%2Ftest%2Fcallback&scope=profile%20email&state=st" \
    "&code_challenge=E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM&code_challenge_method=S256",
    client.authorize_url_for(attempt, BACK)
  )
end

SpinelOauthTest.test "an attempt has a fresh state and verifier and survives its text" do
  client = client_over(SpinelOauth::FakeTransport.new)
  a = client.start_attempt("12", NOW)
  b = client.start_attempt("", NOW)
  assert_equal(43, a.attempt_state.size)
  assert_equal(43, a.attempt_verifier.size)
  assert(a.attempt_state != b.attempt_state)
  assert(a.attempt_state != a.attempt_verifier)
  again = SpinelOauth::Attempt.from_text(a.attempt_text)
  assert_equal(a.attempt_text, again.attempt_text)
  assert_equal("12", again.attempt_owner)
end

SpinelOauthTest.test "finish changes the code for a token and reads the profile" do
  transport = SpinelOauth::FakeTransport.new
  answered(transport)
  client = client_over(transport)
  attempt = client.start_attempt("", NOW)
  grant = client.finish(attempt, "", BACK, good_query(attempt), NOW + 5)
  profile = grant.grant_profile
  assert_equal("7", profile.profile_uid)
  assert_equal("Ann", profile.profile_name)
  assert_equal("ann@example.com", profile.profile_email)
  assert(profile.profile_email_verified?)
  assert_equal("tok-1", grant.grant_access_token)
  token = transport.fake_requests[0]
  assert_equal("POST", token.request_verb)
  assert_equal("https://provider.example/token", token.request_url)
  assert_equal("Basic Y2lkOnMzY3JldA==", token.request_header_map["Authorization"].to_s)
  assert_equal(
    "grant_type=authorization_code&code=code-1&redirect_uri=https%3A%2F%2Fapp.example%2Fauth%2Ftest%2Fcallback" \
    "&code_verifier=#{attempt.attempt_verifier}",
    token.request_form_body
  )
  assert_equal("Bearer tok-1", transport.fake_requests[1].request_header_map["Authorization"].to_s)
end

SpinelOauthTest.test "a callback that answers no attempt sends nothing" do
  transport = SpinelOauth::FakeTransport.new
  client = client_over(transport)
  attempt = client.start_attempt("12", NOW)
  mismatch = "mismatch: the callback answers no sign-in this browser started"
  other = SpinelOauth::CallbackQuery.new("code-1", "x" * 43, "")
  assert_equal(mismatch, refusal(client, attempt, "12", other, NOW))
  assert_equal(mismatch, refusal(client, attempt, "13", good_query(attempt), NOW))
  assert_equal(mismatch, refusal(client, attempt, "", good_query(attempt), NOW))
  empty = SpinelOauth::CallbackQuery.new("code-1", "", "")
  assert_equal(mismatch, refusal(client, SpinelOauth::Attempt.from_text(""), "", empty, NOW))
  elsewhere = SpinelOauth::Attempt.new("other", "st", "", "", NOW)
  assert_equal(mismatch, refusal(client, elsewhere, "", good_query(elsewhere), NOW))
  assert_equal(0, transport.fake_requests.size)
end

SpinelOauthTest.test "an attempt lasts ten minutes" do
  transport = SpinelOauth::FakeTransport.new
  answered(transport)
  client = client_over(transport)
  attempt = client.start_attempt("", NOW)
  expired = "expired: the sign-in took longer than 600 s"
  assert_equal(expired, refusal(client, attempt, "", good_query(attempt), NOW + 601))
  assert_equal(expired, refusal(client, attempt, "", good_query(attempt), NOW - 1))
  assert_equal("", refusal(client, attempt, "", good_query(attempt), NOW + 600))
end

SpinelOauthTest.test "what the provider refuses" do
  transport = SpinelOauth::FakeTransport.new
  client = client_over(transport)
  attempt = client.start_attempt("", NOW)
  state = attempt.attempt_state
  denied = SpinelOauth::CallbackQuery.new("", state, "access_denied")
  assert_equal("denied: the person refused", refusal(client, attempt, "", denied, NOW))
  capitals = SpinelOauth::CallbackQuery.new("", state, "ACCESS_DENIED")
  assert_equal("denied: the person refused", refusal(client, attempt, "", capitals, NOW))
  scope = SpinelOauth::CallbackQuery.new("", state, "invalid_scope\nx")
  assert_equal("provider: the provider answered invalid_scope?x", refusal(client, attempt, "", scope, NOW))
  bare = SpinelOauth::CallbackQuery.new("", state, "")
  assert_equal("provider: the callback has no code", refusal(client, attempt, "", bare, NOW))
  assert_equal(0, transport.fake_requests.size)
end

SpinelOauthTest.test "an error answer's message keeps the code and the secret out" do
  transport = SpinelOauth::FakeTransport.new
  client = client_over(transport)
  attempt = client.start_attempt("", NOW)
  transport.queue_answer(400, "{\"error\":\"invalid_grant\",\"error_description\":\"code-1 of s3cret is spent\"}")
  assert_equal(
    "provider: the token request was answered 400: invalid_grant: [FILTERED] of [FILTERED] is spent",
    refusal(client, attempt, "", good_query(attempt), NOW)
  )
  transport.queue_answer(400, "{\"error\":{\"type\":\"OAuthException\",\"message\":\"Bad code\",\"code\":100}}")
  assert_equal("provider: the token request was answered 400: OAuthException: Bad code",
                               refusal(client, attempt, "", good_query(attempt), NOW))
  transport.queue_answer(200, "{\"access_token\":\"tok-1\",\"id_token\":\"idt-1\"}")
  transport.queue_answer(400, "{\"error\":\"invalid_request\",\"error_description\":\"idt-1 or tok-1 is bad\"}")
  assert_equal(
    "provider: the profile request was answered 400: invalid_request: [FILTERED] or [FILTERED] is bad",
    refusal(client, attempt, "", good_query(attempt), NOW)
  )
  transport.queue_answer(302, "<html>")
  assert_equal("provider: the token request was answered 302: ",
                               refusal(client, attempt, "", good_query(attempt), NOW))
end

SpinelOauthTest.test "answers that do not read" do
  transport = SpinelOauth::FakeTransport.new
  client = client_over(transport)
  attempt = client.start_attempt("", NOW)
  transport.queue_answer(200, "access_token=t")
  assert_equal("provider: the provider's answer is not a JSON object",
                               refusal(client, attempt, "", good_query(attempt), NOW))
  transport.queue_answer(200, "[1]")
  assert_equal("provider: the provider's answer is not a JSON object",
                               refusal(client, attempt, "", good_query(attempt), NOW))
  transport.queue_answer(200, "{\"access_token\":[]}")
  assert_equal("provider: the token answer has no access_token",
                               refusal(client, attempt, "", good_query(attempt), NOW))
  transport.queue_answer(200, "{\"access_token\":\"t\"}")
  transport.queue_answer(200, "{\"name\":\"Ann\"}")
  assert_equal("provider: the profile has no id",
                               refusal(client, attempt, "", good_query(attempt), NOW))
  assert_equal("network: the fake transport has no answer left",
                               refusal(client, attempt, "", good_query(attempt), NOW))
end

SpinelOauthTest.summary
