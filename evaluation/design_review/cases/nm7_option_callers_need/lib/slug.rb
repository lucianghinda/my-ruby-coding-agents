# Turns free text into a lowercase ASCII slug. Cuts at a word boundary so the
# slug is never longer than max_length.
module Slug
  def self.generate(text, max_length:)
    words = ActiveSupport::Inflector.transliterate(text.to_s).downcase.scan(/[a-z0-9]+/)
    words.each_with_object(+"") do |word, slug|
      candidate = slug.empty? ? word : "#{slug}-#{word}"
      break slug if candidate.length > max_length

      slug.replace(candidate)
    end
  end
end
