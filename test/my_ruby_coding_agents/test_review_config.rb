# frozen_string_literal: true

require "test_helper"

class TestReviewConfig < Minitest::Test
  Config = MyRubyCodingAgents::Review::Config

  def test_a_missing_or_empty_file_gives_the_defaults
    [nil, "", "# only a comment\n"].each do |text|
      config = Config.parse(text)

      assert_equal 150, config.size_limit
      assert_equal "gate", config.size_mode
      assert_equal 3, config.logic_runs
      assert_equal Config::SAFETY_PATHS, config.safety_paths
      assert_equal Config::SAFETY_CHANGE_TYPES, config.safety_change_types
      assert_empty config.guidance
    end
  end

  def test_keys_in_the_file_replace_the_defaults
    config = Config.parse("size_limit: 300\nlogic_runs: 1\nsafety_paths: [infra/**]\n" \
                          "safety_change_types: []\nguidance: [docs/style.md]\n")

    assert_equal [300, 1, ["infra/**"], [], ["docs/style.md"]],
                 [config.size_limit, config.logic_runs, config.safety_paths, config.safety_change_types,
                  config.guidance]
    assert_equal 300, config.to_h["size_limit"]
  end

  def test_size_mode_is_gate_or_report_and_anything_else_is_rejected
    report = Config.parse("size_mode: report\n")

    assert_equal %w[report report], [report.size_mode, report.to_h["size_mode"]]
    assert_equal "gate", Config.parse("size_mode: gate\n").size_mode
    ["warn", "Report", "[report]", "", "1"].each do |value|
      assert_raises_with("size_mode must be gate or report") { Config.parse("size_mode: #{value}\n") }
    end
  end

  def test_rejects_unknown_keys_and_a_file_that_is_not_a_mapping
    assert_raises_with("unknown keys: size") { Config.parse("size: 10\n") }
    assert_raises_with("must be a mapping") { Config.parse("- 10\n") }
    assert_raises_with(Config::FILE) { Config.parse("size_limit: [\n") }
  end

  def test_rejects_values_of_the_wrong_type
    assert_raises_with("size_limit must be a whole number") { Config.parse("size_limit: many\n") }
    assert_raises_with("size_limit must be a whole number") { Config.parse("size_limit: 0\n") }
    assert_raises_with("logic_runs must be a whole number") { Config.parse("logic_runs: 0\n") }
    assert_raises_with("safety_paths must be a list") { Config.parse("safety_paths: db/**\n") }
    assert_raises_with("guidance must be a list") { Config.parse("guidance: [1]\n") }
  end

  def test_default_safety_paths_match_nested_files_dotfiles_and_secrets
    config = Config.parse(nil)
    { "db/migrate/20261208_add_total.rb" => "db/migrate/**", "db/migrate/old/1_x.rb" => "db/migrate/**",
      "config/credentials.yml.enc" => "config/credentials*", "config/credentials/production.key" =>
      "config/credentials/**", ".env" => "**/.env*", "deploy/.env.production" => "**/.env*",
      "Gemfile.lock" => "Gemfile.lock", "my_gem.gemspec" => "*.gemspec",
      ".github/workflows/ci.yml" => ".github/workflows/**",
      ".pr-review.yml" => ".pr-review.yml" }.each do |path, pattern|
      assert_equal pattern, config.safety_pattern(path), path
    end
  end

  def test_safe_looking_paths_off_the_list_do_not_match
    config = Config.parse(nil)
    %w[app/models/credential.rb db/seeds.rb lib/tasks/migrate.rake vendor/my_gem.gemspec.txt
       app/models/gemfile.rb].each { |path| assert_nil config.safety_pattern(path), path }
  end

  private

  def assert_raises_with(text, &)
    error = assert_raises(ArgumentError, &)
    assert_includes error.message, text
  end
end
