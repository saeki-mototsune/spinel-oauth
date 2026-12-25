module SpinelOauth
  # One request a provider asks for. The URL and the body can hold the
  # client secret, a code or a token: log neither.
  class HttpRequest
    def initialize(verb, url, form_body, header_map)
      @request_verb = verb
      @request_url = url
      @request_form_body = form_body
      @request_header_map = header_map
    end

    # "GET" or "POST".
    # @return [String]
    def request_verb = @request_verb

    # @return [String]
    def request_url = @request_url

    # The application/x-www-form-urlencoded body, "" for a GET.
    # @return [String]
    def request_form_body = @request_form_body

    # @return [Hash{String => String}]
    def request_header_map = @request_header_map
  end

  # What the provider answered.
  class HttpAnswer
    def initialize(status, body)
      @answer_status = status
      @answer_body = body
    end

    # @return [Integer]
    def answer_status = @answer_status

    # @return [String]
    def answer_body = @answer_body
  end

  # Carries a request to the provider. A program subclasses it over its own
  # HTTP client: with a timeout, over TLS, without following redirects.
  # An SpinelOauth::Error is passed on; wrap what the HTTP client raises in
  # one of kind Error::NETWORK.
  class Transport
    # @param request [HttpRequest]
    # @return [HttpAnswer]
    def perform_oauth_request(request)
      raise Error.new(Error::NETWORK, "no transport for #{request.request_verb}")
    end
  end
end
