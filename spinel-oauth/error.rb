module SpinelOauth
  # Why a sign-in did not finish. The message is for the log: it never
  # holds the client secret, the code or a token (Client redacts them).
  class Error < StandardError
    # The person refused, or closed the provider's page.
    DENIED = "denied"
    # The callback answers no sign-in this browser started: no attempt,
    # another state, another provider or another user.
    MISMATCH = "mismatch"
    # The attempt is older than Attempt::LIFETIME.
    EXPIRED = "expired"
    # The transport raised, or the provider did not answer.
    NETWORK = "network"
    # The provider answered an error, or something that does not read.
    PROVIDER = "provider"

    def initialize(kind, message)
      super(message)
      @oauth_error_kind = kind
    end

    # One of the constants above.
    # @return [String]
    def oauth_error_kind
      @oauth_error_kind
    end
  end
end
