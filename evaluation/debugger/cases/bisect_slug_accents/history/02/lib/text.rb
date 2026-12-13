# frozen_string_literal: true

module Text
  module_function

  def fold(string)
    decomposed = string.unicode_normalize(:nfkd)
    decomposed.gsub(/\p{Mn}/, "")
  end

  def squish(string)
    string.strip.gsub(/\s+/, " ")
  end
end
