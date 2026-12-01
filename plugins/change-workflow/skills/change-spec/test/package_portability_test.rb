# frozen_string_literal: true

require_relative 'test_helper'

# This package is reachable at two paths — `~/.agents/skills/change-spec` and the
# `~/.claude/skills/change-spec` symlink — so a hardcoded absolute path in SKILL.md
# sends the reader to a different copy of the references than the one they loaded,
# and any edit lands in the wrong place.
#
# The second half of this file checks something different and more important: that
# the shape `references/document-shape.md` tells you to write is the same shape
# `scripts/spec_check.rb` enforces. When those two drift, the skill fails in the
# worst way available to it — it tells you the document is wrong while the
# reference says it is right, and there is no way for the reader to tell which one
# to believe.
class PackagePortabilityTest < Minitest::Test
  PKG = File.expand_path('..', __dir__)

  def skill_md
    @skill_md ||= File.read(File.join(PKG, 'SKILL.md'))
  end

  def document_shape
    @document_shape ||= File.read(File.join(PKG, 'references', 'document-shape.md'))
  end

  def reference_files
    Dir.glob(File.join(PKG, 'references', '*.md'))
  end

  def script_files
    Dir.glob(File.join(PKG, 'scripts', '*.rb'))
  end

  def test_skill_md_does_not_hardcode_this_package_path
    offenders = skill_md.lines.each_with_index.filter_map do |line, i|
      "SKILL.md:#{i + 1}: #{line.strip}" if line.match?(%r{/(\.agents|\.claude)/skills/change-spec})
    end

    assert_empty offenders,
                 "SKILL.md must derive the package directory from the skill's own load path, " \
                 'not name one of the two locations it lives at'
  end

  def test_skill_md_tells_the_reader_where_pkg_comes_from
    assert_match(/PKG=<the base directory given when this skill was invoked>/, skill_md)
  end

  def test_every_referenced_file_exists
    named = skill_md.scan(%r{references/([a-z0-9-]+\.md)}).flatten.uniq

    refute_empty named, 'SKILL.md should point at its bundled references'

    missing = named.reject { |name| File.file?(File.join(PKG, 'references', name)) }

    assert_empty missing, "SKILL.md references files that do not exist: #{missing.join(', ')}"
  end

  def test_every_bundled_reference_is_actually_used
    named = skill_md.scan(%r{references/([a-z0-9-]+\.md)}).flatten.uniq
    orphans = reference_files.map { |p| File.basename(p) } - named

    assert_empty orphans, "these references are never pointed at from SKILL.md: #{orphans.join(', ')}"
  end

  def test_every_bundled_script_is_named_in_skill_md
    named = skill_md.scan(%r{scripts/([a-z0-9_]+\.rb)}).flatten.uniq
    orphans = script_files.map { |p| File.basename(p) } - named

    assert_empty orphans, "these scripts are never mentioned in SKILL.md: #{orphans.join(', ')}"
  end

  def test_every_script_skill_md_names_exists
    named = skill_md.scan(%r{\$PKG/(scripts/[a-z0-9_/]+\.rb)}).flatten.uniq

    refute_empty named, 'SKILL.md should show how to run its scripts'

    missing = named.reject { |rel| File.file?(File.join(PKG, rel)) }

    assert_empty missing, "SKILL.md names scripts that do not exist: #{missing.join(', ')}"
  end

  def test_references_only_name_scripts_that_exist
    missing = reference_files.flat_map do |path|
      File.read(path).scan(%r{scripts/([a-z0-9_]+\.rb)}).flatten.uniq
          .reject { |name| File.file?(File.join(PKG, 'scripts', name)) }
          .map { |name| "#{File.basename(path)} -> scripts/#{name}" }
    end

    assert_empty missing, "references name scripts that do not exist: #{missing.join(', ')}"
  end

  # A skill that documents a flag the script does not have sends the reader straight
  # into an error message, and they have no way to tell which of the two is wrong.
  def test_every_documented_flag_exists
    scripts = script_files.to_h { |p| [File.basename(p), File.read(p)] }
    docs = [File.join(PKG, 'SKILL.md')] + reference_files

    problems = docs.flat_map do |doc|
      File.read(doc).scan(%r{(?:scripts/|\bruby ")?([a-z_]+\.rb)((?:[^\n]|\n\s+)*)}).flat_map do |script, tail|
        next [] unless scripts.key?(script)

        tail.scan(/--([a-z-]+)/).flatten.uniq
            .reject { |flag| scripts[script].include?("--#{flag}") }
            .map { |flag| "#{File.basename(doc)}: #{script} has no --#{flag}" }
      end
    end.uniq

    assert_empty problems, problems.join('; ')
  end

  def test_every_script_answers_help
    broken = script_files.reject do |path|
      system('ruby', path, '--help', out: File::NULL, err: File::NULL)
    end

    assert_empty broken, "these scripts fail on --help: #{broken.map { |p| File.basename(p) }.join(', ')}"
  end

  def test_every_script_parses
    files = script_files + Dir.glob(File.join(PKG, 'scripts', 'lib', '**', '*.rb'))
    broken = files.reject { |path| system('ruby', '-c', path, out: File::NULL, err: File::NULL) }

    assert_empty broken, "these do not parse: #{broken.map { |p| File.basename(p) }.join(', ')}"
  end

  def test_skill_md_names_the_skills_it_is_not
    %w[codebase-research].each do |other|
      assert_includes skill_md, other, "SKILL.md should say how this differs from #{other}"
    end
  end

  # The two rules that make this skill different from the plan template it grew out
  # of. If either sentence goes, the document loses the thing it was built for.
  def test_skill_md_states_the_summary_and_open_id_rules
    assert_match(/plain-words summary contains no code/i, skill_md)
    assert_match(/decision-table cell is never empty/i, skill_md)
  end

  # --- the reference and the checker have to agree -----------------------

  def shape_sections
    document_shape.scan(/^## (\d+)\.\s*(.+)$/).map { |number, title| [number.to_i, title.strip] }
  end

  def test_the_document_shape_lists_exactly_the_sections_the_checker_requires
    assert_equal ChangeSpec::Checks::REQUIRED_SECTIONS.map(&:first), shape_sections.map(&:first)
  end

  def test_every_section_title_in_the_shape_matches_the_checkers_pattern
    titles = shape_sections.to_h
    mismatched = ChangeSpec::Checks::REQUIRED_SECTIONS.reject do |number, pattern, _name|
      titles[number].to_s.match?(pattern)
    end

    assert_empty mismatched.map { |number, _, name| "section #{number} (#{name}) -> #{titles[number].inspect}" }
  end

  def test_the_shape_shows_the_appendix_the_checker_looks_for
    assert_match(/^## Appendix/, document_shape)
  end

  # Every literal string the checker searches a document for has to be a string the
  # reference told the writer to type.
  def test_the_shape_uses_the_exact_labels_the_checker_searches_for
    %w[
      1.1
      Reviewed\ by:
      Prose\ words:
      Requirements:
      Repo:
      Date:
      Public\ interface\ change?
      Would\ a\ wrong\ implementation\ fail\ it?
      Verify\ in\ development:
      Verify\ in\ production:
      Call\ tree
      Scenario\ traces
      Pseudocode
      NEW
      CHANGED
      unchanged
    ].each do |label|
      assert_includes document_shape, label,
                      "the checker looks for #{label.inspect} but the document shape never shows it"
    end
  end

  # The skeleton is presented as "copy this", so copying it has to be a clean
  # start. The first version of this reference interleaved its commentary with the
  # example inside one fence: an author who copied the block got three errors from
  # text nobody told them to remove.
  def skeleton
    body = document_shape.split(/^## The skeleton\s*$/, 2).last.to_s
    body[/^`{4,}markdown\n(.*?)\n`{4,}\s*$/m, 1]
  end

  def test_the_skeleton_in_the_shape_passes_the_checker
    refute_nil skeleton, 'document-shape.md has no copy-me skeleton block'

    checks = ChangeSpec::Checks.new(ChangeSpec::Document.new(skeleton)).run
    report = checks.errors.map { |f| "L#{f.line} #{f.code}: #{f.message}" }.join("\n")

    assert_empty checks.errors, "copying the skeleton produces errors:\n#{report}"
  end

  # A writer meets a placeholder rule when the run fails. If the phrase is not in
  # the reference they have no way to know it was a rule.
  def test_every_placeholder_the_checker_rejects_is_listed_in_the_shape
    # Line breaks squashed first: the reference is hard-wrapped, so a listed phrase
    # can legitimately straddle two lines.
    flat = document_shape.downcase.gsub(/\s+/, ' ')
    missing = ChangeSpec::Checks::PLACEHOLDERS.map(&:last).reject { |phrase| flat.include?(phrase.downcase) }

    assert_empty missing, "the checker fails on these and the shape never lists them: #{missing.join(', ')}"
  end

  def test_the_shape_states_the_same_caps_as_the_checker
    {
      ChangeSpec::Checks::MAX_INTERFACE_LINES => 'interface lines',
      ChangeSpec::Checks::MAX_PSEUDOCODE_LINES => 'pseudocode lines',
      ChangeSpec::Checks::MAX_PSEUDOCODE_BLOCKS => 'pseudocode blocks',
      ChangeSpec::Checks::MAX_TABLE_ROWS => 'decision-table rows',
      ChangeSpec::Checks::MAX_EXISTING_FACTS => 'facts in section 3',
      ChangeSpec::Checks::MAX_CALL_TREE_LINES => 'call tree lines',
      ChangeSpec::Checks::MAX_SCENARIOS => 'scenarios',
      ChangeSpec::Checks::MAX_SCENARIO_DIAGRAM_LINES => 'scenario diagram lines'
    }.each do |value, what|
      assert_match(/\b#{value}\b/, document_shape,
                   "the cap on #{what} is #{value} in the checker and never stated in the document shape")
    end
  end

  def test_the_five_summary_questions_are_in_the_shape
    ChangeSpec::Checks::SUMMARY_QUESTIONS.each do |_pattern, question|
      assert_includes document_shape, question,
                      "the checker warns when the summary omits #{question.inspect}, so the shape has to show it"
    end
  end

  # The reader meets a finding as `L112 empty-cell ...` and looks the code up in
  # self-check.md. A code the reference spells differently from the script — with a
  # space instead of a hyphen, say — is a code they cannot find, and the first
  # version of this package had that in it for every code but two.
  def emitted_codes
    { error: ChangeSpec::Checks::ERROR_CODES, warning: ChangeSpec::Checks::WARNING_CODES }
  end

  def self_check_tables
    text = File.read(File.join(PKG, 'references', 'self-check.md'))
    errors, warnings = text.split(/^\*\*Warnings\./, 2)
    { error: errors.to_s.scan(/^\| `([a-z-]+)`/).flatten.uniq,
      warning: warnings.to_s.scan(/^\| `([a-z-]+)`/).flatten.uniq }
  end

  def test_every_code_the_checker_emits_is_documented_in_self_check
    emitted = emitted_codes
    documented = self_check_tables

    assert_empty emitted[:error] - documented[:error],
                 'these error codes are not in the error table in self-check.md'
    assert_empty emitted[:warning] - documented[:warning],
                 'these warning codes are not in the warning table in self-check.md'
  end

  def test_self_check_documents_no_code_the_checker_cannot_emit
    emitted = emitted_codes
    documented = self_check_tables
    all = emitted[:error] + emitted[:warning]

    assert_empty documented[:error] + documented[:warning] - all,
                 'self-check.md documents codes the checker never emits'
    assert_empty documented[:error] & emitted[:warning],
                 'these are documented as errors and emitted as warnings'
    assert_empty documented[:warning] & emitted[:error],
                 'these are documented as warnings and emitted as errors'
  end

  def test_the_banned_words_reference_lists_every_word_the_checker_rejects
    language = File.read(File.join(PKG, 'references', 'writing-rules.md')).downcase.gsub(/\s+/, ' ')
    missing = ChangeSpec::Checks::BANNED_WORDS.map(&:last).reject { |word| language.include?(word.downcase) }

    assert_empty missing,
                 "the checker rejects these words and the language reference never lists them: #{missing.join(', ')}"
  end

  def test_the_jargon_words_the_checker_warns_on_are_listed_too
    language = File.read(File.join(PKG, 'references', 'writing-rules.md')).downcase.gsub(/\s+/, ' ')
    missing = ChangeSpec::Checks::JARGON_WORDS.map(&:last).reject { |word| language.include?(word.downcase) }

    assert_empty missing,
                 "the checker warns on these words and the language reference never lists them: #{missing.join(', ')}"
  end
end
