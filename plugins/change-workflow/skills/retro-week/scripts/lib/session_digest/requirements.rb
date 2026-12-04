# frozen_string_literal: true

module SessionDigest
  # Checked before anything else loads, so it stays in Ruby 2.6 syntax: an
  # older Ruby gets this message instead of a SyntaxError from the rest.
  module Requirements
    MINIMUM_RUBY = [3, 2].freeze

    def self.ruby_problem(version = RUBY_VERSION)
      return nil if (version.split('.').map(&:to_i) <=> MINIMUM_RUBY) >= 0

      "session_digest.rb needs Ruby 3.2 or newer; this is #{version}."
    end
  end
end
