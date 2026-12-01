# frozen_string_literal: true

require_relative 'test_helper'

# This package is loaded from wherever the plugin cache puts it, so a hardcoded absolute
# path in SKILL.md sends the reader to a different copy of the references than the one they
# loaded, and any edit lands in the wrong place.
class PackagePortabilityTest < Minitest::Test
  PKG = File.expand_path('..', __dir__)

  def skill_md
    @skill_md ||= File.read(File.join(PKG, 'SKILL.md'))
  end

  def reference_files
    Dir.glob(File.join(PKG, 'references', '*.md'))
  end

  def script_files
    Dir.glob(File.join(PKG, 'scripts', '*.rb'))
  end

  def test_skill_md_does_not_hardcode_this_package_path
    offenders = skill_md.lines.each_with_index.filter_map do |line, i|
      "SKILL.md:#{i + 1}: #{line.strip}" if line.match?(%r{/(\.agents|\.claude)/skills/codebase-research})
    end

    assert_empty offenders,
                 "SKILL.md must derive the package directory from the skill's own load path, " \
                 'not name one of the two locations it lives at'
  end

  def test_skill_md_tells_the_reader_where_pkg_comes_from
    assert_match(/PKG=<the base directory given when this skill was invoked>/, skill_md)
  end

  # Every reference SKILL.md sends the reader to has to exist, or that lane silently
  # degrades to whatever the agent already believed.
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

  # A reference that names a script has the same problem: the reader follows it and
  # finds nothing.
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
      text = File.read(doc)
      text.scan(%r{(?:scripts/|\bruby ")?([a-z_]+\.rb)((?:[^\n]|\n\s+)*)}).flat_map do |script, tail|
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
    broken = script_files.concat(Dir.glob(File.join(PKG, 'scripts', 'lib', '**', '*.rb'))).reject do |path|
      system('ruby', '-c', path, out: File::NULL, err: File::NULL)
    end

    assert_empty broken, "these scripts do not parse: #{broken.map { |p| File.basename(p) }.join(', ')}"
  end

  def test_skill_md_states_the_documentarian_rule
    assert_match(/Document what is, not what should be/, skill_md)
  end

  def test_skill_md_names_the_skills_it_is_not
    %w[change-spec coherence_reviewer].each do |other|
      assert_includes skill_md, other, "SKILL.md should say how this differs from #{other}"
    end
  end
end
