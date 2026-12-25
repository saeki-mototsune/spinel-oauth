require "json"
require "spinel-oauth/error"

module SpinelOauth
  # A JSON object a provider answered, read as text: a provider's answer is
  # never trusted to have the shape its documentation says.
  class Document
    def initialize(fields)
      @fields = fields
    end

    # @param text [String]
    # @return [Document]
    # @raise [Error] of kind PROVIDER, when text is not a JSON object
    def self.from_json(text)
      parsed = begin
        JSON.parse(text)
      rescue JSON::ParserError
        nil
      end
      raise Error.new(Error::PROVIDER, "the provider's answer is not a JSON object") unless parsed.is_a?(Hash)

      Document.new(parsed)
    end

    # The String or Integer at key as text; "" for anything else.
    # @return [String]
    def field_text(key)
      value = @fields[key]
      return value if value.is_a?(String)
      return value.to_s if value.is_a?(Integer)

      ""
    end

    # The object at key; an empty one for anything else.
    # @return [Document]
    def field_document(key)
      value = @fields[key]
      return Document.new(value) if value.is_a?(Hash)

      Document.new({})
    end
  end
end
