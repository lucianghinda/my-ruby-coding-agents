class Article < ApplicationRecord
  # Search engines show about 75 characters of a URL path.
  URL_SLUG_LENGTH = 75

  before_validation { self.slug ||= Slug.generate(title, max_length: URL_SLUG_LENGTH) }
end
