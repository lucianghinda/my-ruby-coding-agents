# frozen_string_literal: true

# Small string helpers shared by the slug and search code.
module Text
  module_function

  # Removes accents: "é" becomes "e".
  def fold(text)
    text.unicode_normalize(:nfkc).gsub(/\p{Mn}/, "")
  end

  # Trims and collapses runs of whitespace to one space.
  def squish(text)
    text.strip.gsub(/\s+/, " ")
  end
end
