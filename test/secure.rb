# The digests against published vectors, and the percent-encoding.
require "spinel-oauth"
require_relative "support/check"

SpinelOauthTest.test "HMAC-SHA256 (RFC 4231, cases 2 and 6)" do
  assert_equal("5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843",
                               SpinelOauth::Secure.hmac_sha256_hex("Jefe", "what do ya want for nothing?"))
  long_key = ("\xaa" * 131).b
  assert_equal("60e431591ee0b67f0d8a26aacbf5b77f8e0bc6213728c5140546040f0ee37f54",
                               SpinelOauth::Secure.hmac_sha256_hex(long_key, "Test Using Larger Than Block-Size Key - Hash Key First"))
end

SpinelOauthTest.test "the PKCE challenge (RFC 7636, appendix B)" do
  assert_equal("E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM",
                               SpinelOauth::Secure.pkce_challenge("dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk"))
end

SpinelOauthTest.test "percent-encoding" do
  assert_equal("a-._~Z9%20%2B%26%3D%2F%E3%81%82", SpinelOauth::Secure.percent_encode("a-._~Z9 +&=/あ"))
  assert_equal("a=1&b=%26", SpinelOauth::Secure.form_text([["a", "1"], ["b", "&"]]))
end

SpinelOauthTest.test "same_text?" do
  assert(SpinelOauth::Secure.same_text?("abc", "abc"))
  refute(SpinelOauth::Secure.same_text?("abc", "abd"))
  refute(SpinelOauth::Secure.same_text?("abc", "ab"))
end

SpinelOauthTest.summary
