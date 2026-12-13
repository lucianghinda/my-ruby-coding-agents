# frozen_string_literal: true

require_relative "text"

# URL slugs for titles.
module Slug
  module_function

  def for(title)
    words = Text.fold(Text.squish(title)).downcase
    words.gsub(/[^a-z0-9]+/, "-").delete_prefix("-").delete_suffix("-")
  end
end
