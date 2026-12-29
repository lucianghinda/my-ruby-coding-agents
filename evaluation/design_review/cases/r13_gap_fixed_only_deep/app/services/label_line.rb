class LabelLine
  # The courier reads columns 1-5 as the postcode and 6-11 as the weight.
  # A longer postcode would move into the weight.
  def encode(postcode, weight_grams:)
    raise ArgumentError, "postcode must be 5 characters" unless postcode.length == 5

    format("%s%06d", postcode, weight_grams)
  end
end
