# A postcode the courier delivers to.
class Postcode
  class Invalid < StandardError; end

  FORMAT = /\A\d{5}\z/

  # Raises Invalid, which ApplicationController answers with a 400.
  def self.parse(text)
    raise Invalid, "not a postcode" unless text.to_s.match?(FORMAT)

    new(text)
  end

  def initialize(text)
    @text = text
  end

  def to_s = @text
end
