# frozen_string_literal: true

require_relative "text"

# URL slugs for titles.
module Slug
  MAX_LENGTH = 60

  module_function

  def for(title)
    words = Text.fold(Text.squish(title)).downcase.delete("'")
    words.gsub(/[^a-z0-9]+/, "-").delete_prefix("-").delete_suffix("-")[0, MAX_LENGTH].delete_suffix("-")
  end

  # The slug, with -2, -3 ... appended until it is not taken.
  def unique(title, taken)
    base = self.for(title)
    slug = base
    number = 1
    slug = "#{base}-#{number += 1}" while taken.include?(slug)
    slug
  end
end
