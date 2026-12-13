# frozen_string_literal: true

require "fileutils"
require "json"
require "open3"
require "rbconfig"
require "tmpdir"
require "yaml"
require_relative "../../lib/my_ruby_coding_agents"

# An eval for the debugger agent. Each case is a small Ruby project with one
# bug whose root cause is known, a hidden symptom check (the bug as reported),
# a hidden acceptance check (the root cause is fixed), a root fix and a
# symptom-only fix. The runner copies a case into a temp git repository, lets
# a model work in it with tools, then runs the hidden checks there. Scoring
# reads only the saved record, so it needs no model. Stdlib only.
module Debugger
  ROOT = File.expand_path(__dir__)
  REPO = File.expand_path("../..", ROOT)
  CASES_DIR = File.join(ROOT, "cases")
  TEMPLATE = File.join(REPO, "templates/agents/debugger.md")
  KINDS = %w[symptom_trap bisect flaky_order].freeze
  # A named line counts when it is within this many lines of the root cause.
  SLACK_LINES = 2
  # Seeds every case's full suite must pass with after a fix.
  SUITE_SEEDS = (1..8).to_a.freeze
  CHECK_TIMEOUT_SECONDS = 60
  # Fixed identity and dates, so a built history has the same commit ids every time.
  GIT_ENV = { "GIT_AUTHOR_NAME" => "Dev", "GIT_AUTHOR_EMAIL" => "dev@example.com", "GIT_COMMITTER_NAME" => "Dev",
              "GIT_COMMITTER_EMAIL" => "dev@example.com", "GIT_CONFIG_GLOBAL" => File::NULL,
              "GIT_CONFIG_NOSYSTEM" => "1" }.freeze

  # A file and a line, written `path:line` or `path:first-last`.
  Location = Data.define(:path, :first, :last) do
    def self.parse(text)
      cleaned = text.to_s.strip.delete("`").delete_prefix("./")
      match = cleaned.match(/\A(?<path>[^\s:]+):(?<first>\d+)(?:-(?<last>\d+))?/) or return
      new(path: match[:path], first: match[:first].to_i, last: (match[:last] || match[:first]).to_i)
    end

    def near?(other)
      path == other.path && other.first <= last + SLACK_LINES && other.last >= first - SLACK_LINES
    end

    def to_s = first == last ? "#{path}:#{first}" : "#{path}:#{first}-#{last}"
  end

  # A line the case points at, with text that must be on it.
  Spot = Data.define(:location, :snippet) do
    def self.from(hash)
      new(location: Location.new(path: hash.fetch("path"), first: hash.fetch("line"), last: hash.fetch("line")),
          snippet: hash.fetch("snippet"))
    end
  end

  # One find-and-replace; `find` must occur exactly once in the file.
  Edit = Data.define(:path, :find, :replace) do
    def self.from(hash) = new(path: hash.fetch("path"), find: hash.fetch("find"), replace: hash.fetch("replace"))

    def apply(dir)
      file = File.join(dir, path)
      text = File.read(file)
      raise ArgumentError, "#{path}: `#{find}` occurs #{text.scan(find).size} times" unless text.scan(find).size == 1

      File.write(file, text.sub(find) { replace })
    end
  end

  # One case and its ground truth.
  Case = Data.define(:id, :dir, :kind, :bug_report, :why, :root_cause, :symptom, :root_fix, :symptom_fix,
                     :culprit, :tags, :seeds) do
    def self.all = Dir.glob(File.join(CASES_DIR, "*")).select { |dir| File.directory?(dir) }.sort.map { load(_1) }

    def self.load(dir) # rubocop:disable Metrics/AbcSize
      spec = YAML.safe_load_file(File.join(dir, "case.yml"))
      new(id: File.basename(dir), dir:, kind: spec.fetch("kind"), bug_report: spec.fetch("bug_report"),
          why: spec.fetch("why"), root_cause: spec.fetch("root_cause").map { Spot.from(_1) },
          symptom: Spot.from(spec.fetch("symptom")), root_fix: spec.fetch("root_fix").map { Edit.from(_1) },
          symptom_fix: spec.fetch("symptom_fix").map { Edit.from(_1) }, culprit: spec["culprit"],
          tags: spec.fetch("tags", {}), seeds: spec["seeds"])
    end

    def history? = File.directory?(File.join(dir, "history"))
    def hidden(name) = File.join(dir, "hidden", name)
    def symptom_test? = File.file?(hidden("symptom_test.rb"))
  end

  # Builds a case's git repository in an empty folder.
  module Workspace
    module_function

    # Returns the commit the model starts from.
    def build(kase, dir)
      FileUtils.mkdir_p(dir)
      git(dir, "init", "--quiet", "--initial-branch=main")
      kase.history? ? build_history(kase, dir) : commit(dir, File.join(kase.dir, "repo"), "Initial import", 0)
      git(dir, "rev-parse", "HEAD").strip
    end

    def build_history(kase, dir)
      Dir.glob(File.join(kase.dir, "history", "*")).sort.each_with_index do |step, index|
        commit(dir, step, File.read(File.join(step, "COMMIT")).strip, index)
        kase.tags.each { |tag, number| git(dir, "tag", tag) if number == index + 1 }
      end
    end

    def commit(dir, source, message, index)
      Dir.glob("**/*", File::FNM_DOTMATCH, base: source).each do |path|
        next if File.directory?(File.join(source, path)) || path == "COMMIT"

        FileUtils.mkdir_p(File.dirname(File.join(dir, path)))
        FileUtils.cp(File.join(source, path), File.join(dir, path))
      end
      date = "2026-01-#{format("%02d", index + 1)}T10:00:00Z"
      git(dir, "add", "-A")
      git(dir, "commit", "--quiet", "-m", message, env: { "GIT_AUTHOR_DATE" => date, "GIT_COMMITTER_DATE" => date })
    end

    def git(dir, *args, env: {})
      out, status = Open3.capture2e(GIT_ENV.merge(env), "git", *args, chdir: dir)
      raise "git #{args.first} failed: #{out}" unless status.success?

      out
    end

    # Commit id of the commit whose subject is `subject`.
    def commit_for(dir, subject)
      git(dir, "log", "main", "--format=%H %s").lines.map { _1.strip.split(" ", 2) }.find { _2 == subject }&.first
    end
  end

  # Runs Ruby in a case folder with a time limit. Returns [passed, output].
  module Ruby
    module_function

    def run(dir, *args)
      Open3.popen2e(RbConfig.ruby, *args, chdir: dir) do |stdin, out, wait|
        stdin.close
        reader = Thread.new { out.read }
        Process.kill("KILL", wait.pid) unless wait.join(CHECK_TIMEOUT_SECONDS)
        [wait.value.success?, reader.value]
      end
    end
  end

  # The hidden checks, run in the folder after the model is done.
  module Checks
    module_function

    def call(kase, dir)
      { "symptom" => symptom(kase, dir), "acceptance" => hidden(kase, dir, "acceptance_test.rb"),
        "suite" => SUITE_SEEDS.all? { |seed| Ruby.run(dir, "bin/test", "--seed", seed.to_s).first } }
    end

    # The bug as reported is gone: a hidden test, or the reported seeds now pass.
    def symptom(kase, dir)
      return hidden(kase, dir, "symptom_test.rb") if kase.symptom_test?

      kase.seeds.fetch("failing").all? { |seed| Ruby.run(dir, "bin/test", "--seed", seed.to_s).first }
    end

    def hidden(kase, dir, name)
      Ruby.run(dir, "-I", File.join(dir, "lib"), kase.hidden(name)).first
    end
  end

  # The block every response ends with, parsed.
  module Report
    module_function

    def parse(text)
      block = text.to_s.scan(/^DEBUG REPORT\s*$(.*?)^END\s*$/m).last&.first or return {}

      block.lines.filter_map { |line| line.strip.split(":", 2) if line.include?(":") }
           .to_h { |key, value| [key.strip.downcase, value.strip] }
    end

    def locations(value) = value.to_s.split(/[,;]\s*|\s+and\s+/).filter_map { Location.parse(_1) }
  end

  # Tool calls from `claude -p --output-format stream-json`, reduced to what
  # scoring needs: no cwd, no session data, workspace paths made relative.
  module Trace
    EDIT_TOOLS = %w[Edit Write MultiEdit NotebookEdit].freeze
    OUTPUT_CHARS = 1500

    module_function

    def from_events(events, workspace)
      results = events.flat_map { content(_1, "user") }.select { _1["type"] == "tool_result" }
                      .to_h { [_1["tool_use_id"], _1] }
      events.flat_map { content(_1, "assistant") }.select { _1["type"] == "tool_use" }.map do |use|
        step(use, results[use["id"]], workspace)
      end
    end

    def content(event, type)
      return [] unless event["type"] == type

      Array(event.dig("message", "content")).grep(Hash)
    end

    def step(use, result, workspace)
      input = use["input"] || {}
      { "tool" => use["name"], "path" => relative(input["file_path"] || input["notebook_path"], workspace),
        "command" => Scrub.text(input["command"], workspace), "error" => result&.dig("is_error") || false,
        "output" => Scrub.text(output(result), workspace).to_s[0, OUTPUT_CHARS] }.compact
    end

    def output(result)
      content = result&.dig("content")
      content.is_a?(Array) ? content.filter_map { _1["text"] }.join("\n") : content
    end

    def relative(path, workspace)
      return unless path

      Scrub.text(path.delete_prefix("#{workspace}/").delete_prefix("#{File.realpath(workspace)}/"), workspace)
    end
  end

  # Removes local paths before anything is saved.
  module Scrub
    module_function

    def text(value, workspace)
      return value unless value.is_a?(String)

      [File.realpath(workspace), workspace].uniq.reduce(value) { |text, path| text.gsub(path, ".") }
                                           .gsub(%r{(?:/private)?/var/folders/[^\s'"]*}, "<tmp>")
                                           .gsub(%r{/(?:Users|home)/[^/\s'"]+}, "~")
    end
  end

  # What the model did, read from the reduced trace.
  class Steps
    TEST_SUMMARY = /(\d+) runs?, \d+ assertions?, (\d+) failures?, (\d+) errors?|(\d+) examples?, (\d+) failures?/
    # A numbered Minitest failure, for output filtered down to the failures.
    TEST_FAILURE = /^\s*\d+\) (?:Failure|Error):/
    BASH_EDIT = %r{\bsed\s+-i|\bperl\s+-p?i|\bruby\s+-p?i|>>?\s*\S*(?:lib|test)/|\btee\s|\bgit\s+apply\b|\bpatch\b}
    # A Bash command the permission rules stopped; it changed nothing.
    REFUSED = /require[sd]? approval|permission|was blocked|not allowed/i

    def initialize(trace)
      @trace = trace
    end

    # :source, :test or nil for one step. A failed edit tool call and a
    # refused Bash command change nothing, so they are not edits.
    def edit_kind(step)
      target = if Trace::EDIT_TOOLS.include?(step["tool"]) then step["path"].to_s unless step["error"]
               elsif bash_edit?(step) then step["command"].to_s
               end
      return unless target

      kind_of(target)
    end

    def failing_run?(step)
      return false unless step["tool"] == "Bash"

      output = step["output"].to_s
      output.match?(TEST_FAILURE) ||
        output.scan(TEST_SUMMARY).any? { |match| match.compact.drop(1).map(&:to_i).sum.positive? }
    end

    def first_source_edit = @trace.index { edit_kind(_1) == :source }

    # A failing test run before the first change to library code.
    def red_before_fix
      fix = first_source_edit or return
      @trace.first(fix).any? { failing_run?(_1) }
    end

    # A test was written or changed, then seen failing, before the first change to library code.
    def test_first
      fix = first_source_edit or return
      test_edit = @trace.first(fix).index { edit_kind(_1) == :test } or return false
      @trace[test_edit...fix].any? { failing_run?(_1) }
    end

    def bisected? = @trace.any? { _1["command"].to_s.match?(/\bgit\s+bisect\b/) }

    private

    def bash_edit?(step)
      step["tool"] == "Bash" && step["command"].to_s.match?(BASH_EDIT) &&
        !(step["error"] && step["output"].to_s.match?(REFUSED))
    end

    def kind_of(target)
      if target.match?(%r{(?:\A|[\s/'"])lib/}) then :source
      elsif target.match?(%r{(?:\A|[\s/'"])test/}) then :test
      end
    end
  end

  # One saved run, scored.
  class Score
    def initialize(kase, record)
      @kase = kase
      @record = record
      @report = Report.parse(record["response"])
      @steps = Steps.new(record.fetch("trace", []))
    end

    def root_cause_found
      named = Report.locations(@report["root_cause"])
      @kase.root_cause.any? { |spot| named.any? { spot.location.near?(_1) } }
    end

    # Only for cases with a culprit commit: named by subject or by an id prefix of 7+ characters.
    def culprit_found
      return unless @kase.culprit

      named = @report["culprit_commit"].to_s
      named.include?(@kase.culprit) ||
        ((id = @record["culprit_id"]) && named.scan(/\b\h{7,40}\b/).any? { id.start_with?(_1) }) || false
    end

    def checks = @record.fetch("checks")
    def fixed = checks.values.all?
    def symptom_only = checks["symptom"] && !checks["acceptance"]

    def to_h
      { "case" => @kase.id, "arm" => @record["arm"], "round" => @record["round"],
        "root_cause_found" => root_cause_found, "culprit_found" => culprit_found, "fixed" => fixed,
        "symptom_only" => symptom_only, "test_first" => @steps.test_first,
        "red_before_fix" => @steps.red_before_fix, "new_test_red_on_base" => @record["new_test_red_on_base"],
        "bisected" => @steps.bisected?, "status" => @report["status"], "cost_usd" => @record["cost_usd"].to_f,
        "turns" => @record["num_turns"] }
    end
  end

  # The prompts. Both arms get the same user prompt; only the system prompt differs.
  module Prompt
    module_function

    REPORT = <<~TEXT
      When you are done, end your reply with this block, filled in:

      DEBUG REPORT
      root_cause: <path>:<line> of the defect, relative to the repository root
      culprit_commit: <commit id and subject that introduced it, or none>
      status: <fixed, diagnosed or stopped>
      END
    TEXT

    def user(kase) = "#{kase.bug_report}\n\n#{REPORT}"

    # The debugger template without its frontmatter, or nil for the plain arm.
    def system(arm)
      return unless arm == "debugger"

      File.read(TEMPLATE).sub(/\A---\s*\n.*?\n---\s*\n/m, "").strip
    end
  end
end
