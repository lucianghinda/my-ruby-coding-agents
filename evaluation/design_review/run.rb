# frozen_string_literal: true

# Runs the design review golden set through a reviewer and scores it.
#
#   ruby evaluation/design_review/run.rb review --arm new --out DIR [options]
#   ruby evaluation/design_review/run.rb review --arm old --ref origin/main --out DIR
#   ruby evaluation/design_review/run.rb score DIR
#   ruby evaluation/design_review/run.rb prompt CASE_ID [--arm old]
#
# The `new` arm uses the working tree's docs/design-checklist.md; the `old`
# arm reads it from a git ref. Both arms use the working tree's
# coherence-reviewer template, so only the checklist differs. Raw responses go
# to DIR/raw/<case>--<arm>.json; a case with a saved response is skipped, so a
# stopped run resumes where it stopped.

require "digest"
require "fileutils"
require "json"
require "open3"
require "optparse"
require "time"
require "tmpdir"
require_relative "design_review"
require_relative "../../lib/my_ruby_coding_agents"

module DesignReview
  REPO = File.expand_path("../..", ROOT)
  CHECKLIST = "docs/design-checklist.md"
  REVIEWER = "templates/agents/coherence-reviewer.md"

  # Reads the inputs of one arm.
  class Arm
    attr_reader :name, :ref

    def initialize(name, ref)
      @name = name
      @ref = ref
    end

    def checklist
      return File.read(File.join(REPO, CHECKLIST)) if name == "new"

      out, status = Open3.capture2("git", "-C", REPO, "show", "#{ref}:#{CHECKLIST}")
      abort "git show #{ref}:#{CHECKLIST} failed" unless status.success?
      out
    end

    def source = name == "new" ? "working tree" : "#{ref} (#{commit})"
    def commit = Open3.capture2("git", "-C", REPO, "rev-parse", "--short", ref).first.strip
    def reviewer = MyRubyCodingAgents::Templates.source(File.join(REPO, REVIEWER))
    def system_prompt = Prompt.system(reviewer, checklist)
  end

  # One `claude -p` call with no tools, run in an empty folder.
  class ClaudeReviewer
    TIMEOUT_SECONDS = 600

    def initialize(model:, effort:)
      @model = model
      @effort = effort
    end

    def call(system_prompt, prompt)
      Dir.mktmpdir("design-review-") do |dir|
        out, err, status = run(command(system_prompt), prompt, dir)
        raise "claude failed (#{status&.exitstatus}): #{err.lines.last(3).join}" unless status&.success?

        result_message(JSON.parse(out))
      end
    end

    private

    # Newer Claude Code versions print every message; the last one is the result.
    def result_message(parsed)
      parsed.is_a?(Array) ? parsed.find { |message| message["type"] == "result" } : parsed
    end

    def command(system_prompt)
      ["claude", "-p", "--model", @model, "--effort", @effort, "--tools", "", "--strict-mcp-config",
       "--disable-slash-commands", "--no-session-persistence", "--setting-sources", "project",
       "--output-format", "json", "--system-prompt", system_prompt]
    end

    def run(command, prompt, dir)
      Open3.popen3(*command, chdir: dir) do |stdin, stdout, stderr, wait|
        stdin.write(prompt)
        stdin.close
        readers = [Thread.new { stdout.read }, Thread.new { stderr.read }]
        Process.kill("TERM", wait.pid) unless wait.join(TIMEOUT_SECONDS)
        [*readers.map(&:value), wait.value]
      end
    end
  end

  # Writes DIR/inputs.json: SHA-256 of every input, so a later run can tell what changed.
  class Inputs
    def initialize(out)
      @path = File.join(out, "inputs.json")
    end

    def record(arm, system_prompt) # rubocop:disable Metrics/AbcSize
      data = File.exist?(@path) ? JSON.parse(File.read(@path)) : {}
      data["algorithm"] = "SHA-256"
      data["reviewer_template"] = { REVIEWER => sha(File.read(File.join(REPO, REVIEWER))) }
      data["cases"] = Case.all.to_h { |kase| [kase.id, case_sha(kase)] }
      (data["arms"] ||= {})[arm.name] = { checklist: arm.source, checklist_sha256: sha(arm.checklist),
                                          system_prompt_sha256: sha(system_prompt) }
      File.write(@path, JSON.pretty_generate(data))
    end

    private

    def sha(text) = Digest::SHA256.hexdigest(text)

    def case_sha(kase)
      spec = File.read(File.join(CASES_DIR, kase.id, "case.yml"))
      sha(JSON.generate(kase.files.merge("case.yml" => spec)))
    end
  end

  # The `review` command: sends every case to the reviewer and saves raw outputs.
  class Review
    USAGE_KEYS = %w[input_tokens cache_creation_input_tokens cache_read_input_tokens output_tokens].freeze

    def initialize(arm:, out:, reviewer:, cases:, jobs:)
      @arm = arm
      @out = out
      @reviewer = reviewer
      @cases = cases
      @jobs = jobs
    end

    def call
      FileUtils.mkdir_p(File.join(@out, "raw"))
      system_prompt = @arm.system_prompt
      Inputs.new(@out).record(@arm, system_prompt)
      queue = Queue.new
      @cases.each { |kase| queue << kase }
      workers = Array.new(@jobs) { Thread.new { work(queue, system_prompt) } }
      workers.each(&:join)
    end

    private

    def work(queue, system_prompt)
      until (kase = pop(queue)).nil?
        path = File.join(@out, "raw", "#{kase.id}--#{@arm.name}.json")
        next if File.exist?(path)

        save(path, kase, system_prompt)
      end
    end

    def pop(queue)
      queue.pop(true)
    rescue ThreadError
      nil
    end

    def save(path, kase, system_prompt)
      started = Time.now.utc
      result = @reviewer.call(system_prompt, Prompt.user(kase))
      File.write(path, JSON.pretty_generate(record(kase, started, result)))
      progress(kase, "#{Findings.parse(result["result"])&.size.inspect} findings")
    rescue StandardError => e
      progress(kase, e.message)
    end

    def progress(kase, message) = warn("#{kase.id} #{@arm.name}: #{message}")

    def record(kase, started, result)
      { case: kase.id, arm: @arm.name, checklist: @arm.source, models: result["modelUsage"]&.keys,
        started_at: started.iso8601(3),
        finished_at: Time.now.utc.iso8601(3), duration_ms: result["duration_ms"],
        cost_usd: result["total_cost_usd"], usage: result["usage"]&.slice(*USAGE_KEYS),
        is_error: result["is_error"], response: result["result"] }
    end
  end

  # The `score` command: scores every saved response and writes scores.json.
  class Scoring
    def initialize(out)
      @out = out
      @cases = Case.all.to_h { |kase| [kase.id, kase] }
    end

    def call
      by_arm = raw_files.group_by { |record| record["arm"] }.transform_values { |records| scores(records) }
      File.write(File.join(@out, "scores.json"), JSON.pretty_generate(summary(by_arm)))
      puts Table.new(by_arm).to_markdown
    end

    private

    def raw_files = Dir.glob(File.join(@out, "raw", "*.json")).sort.map { |path| JSON.parse(File.read(path)) }

    def scores(records)
      records.map do |record|
        findings = Findings.parse(record["response"])
        warn "#{record["case"]} #{record["arm"]}: no FINDINGS block" if findings.nil?
        Score.new(@cases.fetch(record["case"]), findings || [])
      end
    end

    def summary(by_arm)
      by_arm.to_h do |arm, scores|
        tally = Tally.new(scores)
        [arm, { cases: scores.map(&:to_h), total: tally.row.to_h, shared_rules: tally.row(1..11).to_h,
                per_rule: RULES.to_h { |rule| [rule, tally.row(rule).to_h] },
                relabelled: scores.sum { |score| score.relabelled.size },
                near_misses_flagged: tally.near_misses_flagged, clean_cases_flagged: tally.clean_cases_flagged }]
      end
    end
  end

  # Markdown table of precision and recall per rule, one column group per arm.
  class Table
    def initialize(by_arm)
      @tallies = by_arm.sort.to_h { |arm, scores| [arm, Tally.new(scores)] }
    end

    def to_markdown
      header = ["Rule", *@tallies.keys.flat_map { |arm| ["#{arm} TP/FP/miss", "#{arm} P", "#{arm} R", "#{arm} loc R"] }]
      rows = RULES.map { |rule| line(rule.to_s, rule) } + [line("1-11", 1..11), line("all", RULES)]
      [header, header.map { "---" }, *rows].map { |cells| "| #{cells.join(" | ")} |" }.join("\n")
    end

    private

    def line(label, rules)
      [label, *@tallies.values.flat_map { |tally| cells(tally.row(rules)) }]
    end

    def cells(row)
      ["#{row.tp}/#{row.fp}/#{row.miss}", *[row.precision, row.recall, row.location_recall].map do |value|
        value || "-"
      end]
    end
  end

  # Command line entry point.
  module CLI
    def self.run(argv)
      command = argv.shift
      options = parse(argv)
      case command
      when "review" then review(options)
      when "score" then Scoring.new(argv.fetch(0)).call
      when "prompt" then print_prompt(argv.fetch(0), options)
      else abort "usage: run.rb review|score|prompt (see the file header)"
      end
    end

    def self.parse(argv)
      options = { arm: "new", ref: "origin/main", model: "opus", effort: "medium", jobs: 4, cases: nil, out: nil }
      OptionParser.new do |parser|
        %i[arm ref model effort out].each { |key| parser.on("--#{key} VALUE") { |value| options[key] = value } }
        parser.on("--jobs N", Integer) { |value| options[:jobs] = value }
        parser.on("--cases IDS", Array) { |value| options[:cases] = value }
      end.parse!(argv)
      options
    end

    def self.review(options) # rubocop:disable Metrics/AbcSize
      abort "--out DIR is required" unless options[:out]
      cases = Case.all
      cases = cases.select { |kase| options[:cases].include?(kase.id) } if options[:cases]
      Review.new(arm: Arm.new(options[:arm], options[:ref]), out: options[:out], cases: cases, jobs: options[:jobs],
                 reviewer: ClaudeReviewer.new(model: options[:model], effort: options[:effort])).call
    end

    def self.print_prompt(case_id, options)
      kase = Case.all.find { |candidate| candidate.id == case_id } or abort "no case #{case_id}"
      puts Arm.new(options[:arm], options[:ref]).system_prompt, "\n----- user -----\n", Prompt.user(kase)
    end
  end
end

DesignReview::CLI.run(ARGV) if $PROGRAM_NAME == __FILE__
