module SpinelOauth
  # Who signed in, as the provider tells it. Only the uid is always there;
  # any other text is "" when the provider does not give it.
  class Profile
    def initialize(uid, full_name, email, email_verified, image_url)
      @profile_uid = uid
      @profile_name = full_name
      @profile_email = email
      @profile_email_verified = email_verified
      @profile_image_url = image_url
    end

    # The account's id at the provider: with the provider's name, what
    # identifies the person. Never the email address.
    # @return [String]
    def profile_uid = @profile_uid

    # @return [String]
    def profile_name = @profile_name

    # @return [String]
    def profile_email = @profile_email

    # Whether the provider says the person has shown the address is theirs.
    # @return [Boolean]
    def profile_email_verified? = @profile_email_verified

    # @return [String]
    def profile_image_url = @profile_image_url
  end
end
