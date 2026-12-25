require "base64"
require "digest"
require "securerandom"

module SpinelOauth
  # Random values, digests and the percent-encoding.
  module Secure
    HMAC_BLOCK = 64
    HEX = "0123456789ABCDEF"

    # 32 random bytes as 43 base64url characters: a state, or a PKCE
    # verifier (RFC 7636 asks for 43 to 128).
    # @return [String]
    def self.random_text
      Secure.base64url(SecureRandom.random_bytes(32))
    end

    # The S256 challenge of a verifier.
    # @return [String]
    def self.pkce_challenge(verifier)
      Secure.base64url(Digest::SHA256.digest(verifier))
    end

    # @return [String]
    def self.base64url(bytes)
      Base64.urlsafe_encode64(bytes, padding: false)
    end

    # The HMAC-SHA256 of data in lowercase hex.
    # @return [String]
    def self.hmac_sha256_hex(key, data)
      block = key.to_s.b # NOTES.md rule 62
      block = Digest::SHA256.digest(block) if block.bytesize > HMAC_BLOCK
      inner = ("\x36" * HMAC_BLOCK).b
      outer = ("\x5c" * HMAC_BLOCK).b
      i = 0
      while i < block.bytesize
        byte = block.getbyte(i).to_i
        inner.setbyte(i, byte ^ 0x36)
        outer.setbyte(i, byte ^ 0x5c)
        i += 1
      end
      Digest::SHA256.hexdigest(outer + Digest::SHA256.digest(inner + data.b))
    end

    # Whether a and b are the same bytes, in a time that does not tell
    # where they differ.
    # @return [Boolean]
    def self.same_text?(a, b)
      left = a.to_s # NOTES.md rule 62
      right = b.to_s
      return false if left.bytesize != right.bytesize

      diff = 0
      i = 0
      while i < left.bytesize
        diff |= left.getbyte(i).to_i ^ right.getbyte(i).to_i
        i += 1
      end
      diff == 0
    end

    # value percent-encoded (RFC 3986: letters, digits and -._~ stay), for
    # a query and for a form body.
    # @return [String]
    def self.percent_encode(value)
      out = +""
      text = value.to_s
      i = 0
      while i < text.bytesize
        b = text.getbyte(i).to_i
        if Secure.unreserved?(b)
          out << b.chr
        else
          out << "%" << HEX[b >> 4, 1].to_s << HEX[b & 15, 1].to_s
        end
        i += 1
      end
      out
    end

    # @return [Boolean]
    def self.unreserved?(b)
      (b >= 97 && b <= 122) || (b >= 65 && b <= 90) || (b >= 48 && b <= 57) ||
        b == 45 || b == 46 || b == 95 || b == 126
    end

    # name=value pairs joined by "&", in the order given.
    # @param pairs [Array<Array<String>>]
    # @return [String]
    def self.form_text(pairs)
      out = +""
      pairs.each do |pair|
        out << "&" unless out.empty?
        out << Secure.percent_encode(pair[0]) << "=" << Secure.percent_encode(pair[1])
      end
      out
    end
  end
end
