require "spinel-oauth/secure"

module SpinelOauth
  # One sign-in under way, from the button to the callback. The program
  # keeps `attempt_text` where only this browser's requests bring it back
  # and nobody can read it (an encrypted session), and drops it at the
  # first callback, so it answers once.
  class Attempt
    # Seconds a person has for the provider's page.
    LIFETIME = 600

    def initialize(provider_name, state, verifier, owner, started)
      @attempt_provider = provider_name
      @attempt_state = state
      @attempt_verifier = verifier
      @attempt_owner = owner
      @attempt_started = started
    end

    # @param owner [String] the signed-in user's id when the attempt adds
    #   an account to that user, "" for a sign-in
    # @param now [Integer] seconds since the epoch
    # @return [Attempt]
    def self.start(provider_name, pkce, owner, now)
      state = Secure.random_text # NOTES.md rule 58
      verifier = pkce ? Secure.random_text : ""
      Attempt.new(provider_name, state, verifier, owner, now)
    end

    # The attempt attempt_text wrote; one that matches nothing for any
    # other text.
    # @return [Attempt]
    def self.from_text(text)
      parts = text.split("|", -1)
      return Attempt.new("", "", "", "", 0) unless parts.size == 5

      Attempt.new(parts[0].to_s, parts[1].to_s, parts[2].to_s, parts[3].to_s, parts[4].to_s.to_i)
    end

    # @return [String]
    def attempt_text
      "#{@attempt_provider}|#{@attempt_state}|#{@attempt_verifier}|#{@attempt_owner}|#{@attempt_started}"
    end

    # @return [String]
    def attempt_provider = @attempt_provider

    # @return [String]
    def attempt_state = @attempt_state

    # @return [String]
    def attempt_verifier = @attempt_verifier

    # @return [String]
    def attempt_owner = @attempt_owner

    # Whether a callback with this state, for this provider and by this
    # user, answers the attempt.
    # @return [Boolean]
    def answers?(provider_name, state, owner)
      return false if @attempt_state.empty?

      Secure.same_text?(@attempt_state, state) && @attempt_provider == provider_name && @attempt_owner == owner
    end

    # @return [Boolean]
    def attempt_expired?(now)
      now < @attempt_started || now - @attempt_started > LIFETIME
    end
  end
end
