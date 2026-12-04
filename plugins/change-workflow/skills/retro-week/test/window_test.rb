# frozen_string_literal: true

require_relative 'test_helper'

class WindowTest < Minitest::Test
  def test_a_week_runs_from_monday_to_the_next_monday
    window = SessionDigest::Window.week(Date.new(2026, 12, 4))

    assert_equal '2026-W49', window.label
    assert_equal Time.local(2026, 11, 30), window.from
    assert_equal Time.local(2026, 12, 7), window.to
    assert_equal Date.new(2026, 12, 6), window.last_day
  end

  def test_the_week_label_uses_the_iso_year
    assert_equal '2026-W53', SessionDigest::Window.week(Date.new(2027, 1, 1)).label
  end

  def test_an_iso_week_is_read_back
    assert_equal Time.local(2026, 11, 23), SessionDigest::Window.iso_week('2026-W48').from
  end

  def test_a_malformed_week_is_refused
    assert_raises(ArgumentError) { SessionDigest::Window.iso_week('2026-48') }
    assert_raises(ArgumentError) { SessionDigest::Window.iso_week('2026-W60') }
  end

  def test_a_day_range_includes_both_days
    window = SessionDigest::Window.days(Date.new(2026, 12, 1), Date.new(2026, 12, 2))

    assert window.cover?(Time.local(2026, 12, 2, 23, 59))
    refute window.cover?(Time.local(2026, 12, 3))
    assert_equal '2026-12-01..2026-12-02', window.label
  end

  def test_a_range_ending_before_it_starts_is_refused
    assert_raises(ArgumentError) { SessionDigest::Window.days(Date.new(2026, 12, 2), Date.new(2026, 12, 1)) }
  end

  def test_relative_day_names
    today = Date.new(2026, 12, 4)

    assert_equal today, SessionDigest::Window.parse_day('today', today)
    assert_equal Date.new(2026, 12, 3), SessionDigest::Window.parse_day('yesterday', today)
    assert_raises(ArgumentError) { SessionDigest::Window.parse_day('last tuesday', today) }
  end
end
