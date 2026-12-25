require "spinel-oauth/attempt"
require "spinel-oauth/error"
require "spinel-oauth/provider"

module SpinelOauth
  # What a finished sign-in gives: the profile, and the access token for a
  # program that goes on to call the provider's API.
  class Grant
    def initialize(profile, access_token)
      @grant_profile = profile
      @grant_access_token = access_token
    end

    # @return [Profile]
    def grant_profile = @grant_profile

    # @return [String]
    def grant_access_token = @grant_access_token
  end

  # Runs the authorization code flow with one provider.
  #
  #   client = SpinelOauth::Client.new(provider, MyTransport.new)
  #   attempt = client.start_attempt("", Time.now.to_i)
  #   session[:oauth] = attempt.attempt_text
  #   redirect_to client.authorize_url_for(attempt, callback_url)
  #   # and in the callback, with a CallbackQuery of its parameters
  #   attempt = SpinelOauth::Attempt.from_text(session.delete(:oauth).to_s)
  #   grant = client.finish(attempt, "", callback_url, callback, Time.now.to_i)
  class Client
    # The most of a provider's own error text a message carries.
    MAX_ERROR_TEXT = 200

    def initialize(provider, transport)
      @provider = provider
      @transport = transport
    end

    # @param owner [String] as Attempt.start
    # @return [Attempt]
    def start_attempt(owner, now)
      Attempt.start(@provider.provider_name, @provider.uses_pkce?, owner, now)
    end

    # Where to send the browser.
    # @return [String]
    def authorize_url_for(attempt, redirect_uri)
      verifier = attempt.attempt_verifier
      challenge = verifier.empty? ? "" : Secure.pkce_challenge(verifier)
      @provider.authorize_url(redirect_uri, attempt.attempt_state, challenge)
    end

    # Checks the callback against the attempt, changes its code for a token
    # and reads the profile.
    # @param owner [String] the signed-in user's id now, "" for a visitor
    # @param redirect_uri [String] the one authorize_url_for was given
    # @param callback [CallbackQuery] what the provider sent back
    # @return [Grant]
    # @raise [Error]
    def finish(attempt, owner, redirect_uri, callback, now)
      unless attempt.answers?(@provider.provider_name, callback.callback_state, owner)
        raise Error.new(Error::MISMATCH, "the callback answers no sign-in this browser started")
      end
      raise Error.new(Error::EXPIRED, "the sign-in took longer than #{Attempt::LIFETIME} s") if attempt.attempt_expired?(now)

      refused = callback.callback_error
      # RFC 6749 spells it in lower case, LINE's documentation in capitals.
      raise Error.new(Error::DENIED, "the person refused") if refused.downcase == "access_denied"
      unless refused.empty?
        message = "the provider answered #{Client.printable(refused)}" # NOTES.md rule 58
        raise Error.new(Error::PROVIDER, message)
      end

      code = callback.callback_code
      raise Error.new(Error::PROVIDER, "the callback has no code") if code.empty?

      token = fetch_token(code, redirect_uri, attempt.attempt_verifier)
      profile = fetch_profile(token)
      access_token = token.field_text("access_token")
      Grant.new(profile, access_token)
    end

    # The token endpoint's whole answer.
    # @return [Document]
    def fetch_token(code, redirect_uri, verifier)
      document = fetch_document(@provider.token_request(code, redirect_uri, verifier), "token", [code])
      raise Error.new(Error::PROVIDER, "the token answer has no access_token") if document.field_text("access_token").empty?

      document
    end

    # @param token [Document] the token endpoint's answer
    # @return [Profile]
    def fetch_profile(token)
      sent = [token.field_text("access_token"), token.field_text("id_token")]
      profile = @provider.read_profile(fetch_document(@provider.profile_request(token), "profile", sent))
      raise Error.new(Error::PROVIDER, "the profile has no id") if profile.profile_uid.empty?

      profile
    end

    # The answer to a request as a Document; `sent` holds the code or the
    # tokens it carried, kept out of the message with the client secret.
    # @return [Document]
    def fetch_document(request, step, sent)
      answer = @transport.perform_oauth_request(request)
      status = answer.answer_status
      return Document.from_json(answer.answer_body) if status >= 200 && status < 300

      detail = Client.error_detail(answer.answer_body)
      (sent + [@provider.client_secret]).each do |hidden|
        detail = detail.gsub(hidden, "[FILTERED]") unless hidden.empty?
      end
      message = "the #{step} request was answered #{status}: #{Client.printable(detail)}"
      raise Error.new(Error::PROVIDER, message)
    end

    # What an error body says: RFC 6749's error and error_description,
    # an error object's type and message (Facebook), or a problem's title
    # and detail (X). "" when it is none of them.
    # @return [String]
    def self.error_detail(body)
      document = begin
        Document.from_json(body)
      rescue Error
        return ""
      end
      nested = document.field_document("error")
      parts = [document.field_text("error"), document.field_text("error_description"),
               nested.field_text("type"), nested.field_text("message"),
               document.field_text("title"), document.field_text("detail")]
      parts.reject(&:empty?).join(": ")
    end

    # text on one line, without control characters, cut to MAX_ERROR_TEXT
    # bytes.
    # @return [String]
    def self.printable(text)
      s = text.to_s # NOTES.md rule 62
      out = +""
      i = 0
      while i < s.bytesize && i < MAX_ERROR_TEXT
        b = s.getbyte(i).to_i
        out << (b >= 32 && b < 127 ? b.chr : "?")
        i += 1
      end
      out
    end
  end

  # The callback's query parameters, "" for each one missing.
  class CallbackQuery
    def initialize(code, state, error)
      @callback_code = code
      @callback_state = state
      @callback_error = error
    end

    # @return [String]
    def callback_code = @callback_code

    # @return [String]
    def callback_state = @callback_state

    # @return [String]
    def callback_error = @callback_error
  end
end
