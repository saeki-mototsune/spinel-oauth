# Not loaded by `require "spinel-oauth"`: for tests, of this library, of a
# provider or of a program that signs people in.
require "spinel-oauth/client"

module SpinelOauth
  # A transport that connects nowhere: it answers what it was told to, in
  # order, and keeps the requests it was given.
  #
  #   transport = SpinelOauth::FakeTransport.new
  #   transport.queue_answer(200, '{"access_token":"t"}')
  #   transport.queue_answer(200, '{"id":"7","name":"Ann"}')
  class FakeTransport < Transport
    def initialize
      @fake_answers = Array.new(0) { HttpAnswer.new(0, "") }
      @fake_requests = Array.new(0) { HttpRequest.new("", "", "", { "" => "" }) }
    end

    # @return [nil]
    def queue_answer(status, body)
      @fake_answers << HttpAnswer.new(status, body)
      nil
    end

    # @return [Array<HttpRequest>]
    def fake_requests = @fake_requests

    # @return [HttpAnswer]
    def perform_oauth_request(request)
      @fake_requests << request
      raise Error.new(Error::NETWORK, "the fake transport has no answer left") if @fake_answers.empty?

      @fake_answers.shift
    end
  end

  # A provider that follows RFC 6749 and RFC 7636 to the letter, at a host
  # that does not exist. Its profile says itself whether the email is
  # verified.
  class TestProvider < Provider
    # @return [String]
    def provider_name = "test"

    # @return [String]
    def provider_label = "Test"

    # @return [String]
    def authorize_endpoint = "https://provider.example/authorize"

    # @return [String]
    def token_endpoint = "https://provider.example/token"

    # @return [String]
    def profile_endpoint = "https://provider.example/me"

    # @return [String]
    def scope_text = "profile email"

    # @return [Profile]
    def read_profile(document)
      uid = document.field_text("id")
      full_name = document.field_text("name")
      email = document.field_text("email")
      Profile.new(uid, full_name, email, document.field_text("email_status") == "verified", "")
    end
  end
end
