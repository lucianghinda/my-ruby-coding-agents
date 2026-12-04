# frozen_string_literal: true

require 'date'

module SessionDigest
  # The time span a digest covers: [from, to), in local time. An ISO week runs
  # from Monday 00:00 to the next Monday 00:00.
  class Window
    attr_reader :from, :to, :label

    def self.week(date)
      monday = date - (date.cwday - 1)
      new(monday, monday + 7, format('%<year>d-W%<week>02d', year: monday.cwyear, week: monday.cweek))
    end

    # "2026-W49" -> that ISO week.
    def self.iso_week(text)
      match = /\A(\d{4})-W(\d{1,2})\z/.match(text) or raise ArgumentError, "not an ISO week: #{text} (use 2026-W49)"

      week(Date.commercial(match[1].to_i, match[2].to_i, 1))
    rescue Date::Error
      raise ArgumentError, "not an ISO week: #{text}"
    end

    # Both days inclusive.
    def self.days(first, last)
      raise ArgumentError, "--from #{first} is after --to #{last}" if first > last

      new(first, last + 1, first == last ? first.iso8601 : "#{first.iso8601}..#{last.iso8601}")
    end

    # "today", "yesterday" or YYYY-MM-DD.
    def self.parse_day(text, today)
      case text
      when 'today' then today
      when 'yesterday' then today - 1
      else Date.iso8601(text)
      end
    rescue Date::Error
      raise ArgumentError, "not a date: #{text} (use YYYY-MM-DD, today or yesterday)"
    end

    def initialize(first_day, end_day, label)
      @from = Time.local(first_day.year, first_day.month, first_day.day)
      @to = Time.local(end_day.year, end_day.month, end_day.day)
      @label = label
    end

    def last_day
      (@to.to_date - 1)
    end

    def cover?(time)
      time >= from && time < to
    end
  end
end
