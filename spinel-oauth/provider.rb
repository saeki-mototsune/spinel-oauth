require "spinel-oauth/document"
require "spinel-oauth/http"
require "spinel-oauth/profile"
require "spinel-oauth/secure"

module SpinelOauth
  # One OAuth 2.0 provider. A subclass says where its endpoints are, which
  # scopes to ask for and how to read its profile; it overrides the rest
  # only where the provider differs from RFC 6749.
  class Provider
    def initialize(client_id, client_secret)
      @client_id = client_id
      @client_secret = client_secret
    end

    # @return [String]
    def client_id = @client_id

    # @return [String]
    def client_secret = @client_secret

    # Whether both the client id and the secret are set.
    # @return [Boolean]
    def provider_configured? = !@client_id.empty? && !@client_secret.empty?

    # The name in URLs and in the database: "x".
    # @return [String]
    def provider_name = ""

    # The name people read: "X".
    # @return [String]
    def provider_label = provider_name

    # The page the browser is sent to.
    # @return [String]
    def authorize_endpoint = ""

    # @return [String]
    def token_endpoint = ""

    # @return [String]
    def profile_endpoint = ""

    # The scopes, separated as the provider wants them.
    # @return [String]
    def scope_text = ""

    # Whether the flow carries a PKCE challenge (S256).
    # @return [Boolean]
    def uses_pkce? = true

    # @param challenge [String] "" when uses_pkce? is false
    # @return [String]
    def authorize_url(redirect_uri, state, challenge)
      pairs = [["response_type", "code"], ["client_id", @client_id], ["redirect_uri", redirect_uri],
               ["scope", scope_text], ["state", state]]
      unless challenge.empty?
        pairs << ["code_challenge", challenge]
        pairs << ["code_challenge_method", "S256"]
      end
      "#{authorize_endpoint}?#{Secure.form_text(pairs)}"
    end

    # Changes the code for a token: a POST with HTTP Basic authentication.
    # @param verifier [String] "" when uses_pkce? is false
    # @return [HttpRequest]
    def token_request(code, redirect_uri, verifier)
      pairs = [["grant_type", "authorization_code"], ["code", code], ["redirect_uri", redirect_uri]]
      pairs << ["code_verifier", verifier] unless verifier.empty?
      url = token_endpoint # NOTES.md rule 58
      body = Secure.form_text(pairs)
      headers = { "Authorization" => basic_authorization }
      HttpRequest.new("POST", url, body, headers)
    end

    # @return [String]
    def basic_authorization
      "Basic #{Base64.strict_encode64("#{@client_id}:#{@client_secret}")}"
    end

    # @param token [Document] the token endpoint's whole answer: its
    #   access_token, and its id_token where the provider sends one
    # @return [HttpRequest]
    def profile_request(token)
      url = profile_endpoint
      headers = { "Authorization" => "Bearer #{token.field_text("access_token")}" }
      HttpRequest.new("GET", url, "", headers)
    end

    # @param document [Document] what the profile endpoint answered
    # @return [Profile]
    def read_profile(document)
      uid = document.field_text("id")
      full_name = document.field_text("name")
      Profile.new(uid, full_name, "", false, "")
    end
  end
end
