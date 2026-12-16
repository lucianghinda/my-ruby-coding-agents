# frozen_string_literal: true

# Runs the pr-reviewer checks on the golden set and scores them.
#
#   ruby evaluation/pr_review/run.rb review --out DIR [--set real] [--checks NAMES] [--max-usd N] [--runs 2]
#                                           [--cases IDS] [--jobs 4]
#   ruby evaluation/pr_review/run.rb score DIR
#   ruby evaluation/pr_review/run.rb prompt CASE_ID CHECK
#   ruby evaluation/pr_review/run.rb estimate [--set real] [--checks NAMES] [--runs 2]
#
# --set picks the cases: fixtures (the default, small hand-written pull
# requests), real (public commits replayed where a known bug existed) or all.
# `review` records the set in DIR/inputs.json and `score` reads it from there.
# --checks limits the model calls to those checks (for the real set, where
# only logical_correctness is graded in most cases); the others score as invalid.
# --max-usd stops the run before a call that could take the folder's total cost
# past N dollars.
# `estimate` calls no model: it prints the prompt sizes of a set and a cost range.
#
# Two arms differ only in the logical_correctness check: `single` runs it once,
# `multi` up to three times in sequence, each run told what earlier runs found.
# The other checks and the first logic run are shared: `multi` is `single` plus
# the extra logic runs, so the arms differ only by those runs.
#
# Each model call is one `claude -p` with no tools, run in an empty folder.
# Raw responses go to DIR/raw/r<N>/<case>/<check>.<run>.json (logic runs 2 and
# 3 under multi/). A saved response is reused, so a stopped run resumes.

require "digest"
require "optparse"
require "time"
require "tmpdir"
require_relative "pr_review"

module PrReview
  TEMPLATE = File.join(REPO, "templates/agents/pr-reviewer.md")
  ARMS = { "single" => 1, "multi" => 3 }.freeze

  # The reviewer's instructions: the template body with the gem's words filled in.
  SYSTEM_PROMPT = Prompt.system(MyRubyCodingAgents::Templates.source(TEMPLATE)).freeze

  # One `claude -p` call with no tools.
  class ClaudeReviewer
    TIMEOUT_SECONDS = 600
    USAGE_KEYS = %w[input_tokens cache_creation_input_tokens cache_read_input_tokens output_tokens].freeze

    def initialize(model:, effort:)
      @model = model
      @effort = effort
    end

    def label = "#{@model} (#{@effort})"

    def call(system_prompt, prompt)
      Dir.mktmpdir("pr-review-call-") do |dir|
        out, err, status = run(command(system_prompt), prompt, dir)
        raise "claude failed (#{status&.exitstatus}): #{err.lines.last(3).join}" unless status&.success?

        parsed = JSON.parse(out)
        parsed.is_a?(Array) ? parsed.find { |message| message["type"] == "result" } : parsed
      end
    end

    private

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

  # Wraps a reviewer and stops calling the model before the spend can pass a
  # cap. Each call first holds its assumed worst cost; a call that does not fit
  # under the cap is refused (nil), so its run stays without a result.
  class CappedReviewer
    # Twice the first-round rate of the 2026-12-08 run, plus a flat part for
    # the reply and the thinking.
    WORST_USD_PER_1K_CHARS = 0.0064
    WORST_FLAT_USD = 0.5

    # spent is what the results folder already cost before this run.
    def initialize(reviewer, cap:, spent: 0.0)
      @reviewer = reviewer
      @cap = cap
      @spent = spent
      @held = 0.0
      @mutex = Mutex.new
    end

    def label = @reviewer.label
    def spent = @mutex.synchronize { @spent }

    def call(system_prompt, prompt)
      hold = WORST_FLAT_USD + ((system_prompt.size + prompt.size) / 1000.0 * WORST_USD_PER_1K_CHARS)
      return refuse(hold) unless reserve(hold)

      result = @reviewer.call(system_prompt, prompt)
      @mutex.synchronize do
        @held -= hold
        @spent += result["total_cost_usd"].to_f
      end
      result
    end

    private

    # A call that raises keeps its hold: its cost is unknown.
    def reserve(hold)
      @mutex.synchronize { @spent + @held + hold <= @cap && (@held += hold) }
    end

    def refuse(hold)
      warn format("cap $%<cap>.2f: call not made (spent $%<spent>.2f, this call could cost $%<hold>.2f)",
                  cap: @cap, spent: spent, hold:)
      nil
    end
  end

  # Where each raw response lives. Logic runs after the first belong to multi.
  module RawPath
    def self.for(out, round, kase, run)
      arm_dir = run.check == LOGIC && run.number > 1 ? "multi" : ""
      File.join(out, "raw", "r#{round}", kase.id, arm_dir, "#{run.check}.#{run.number}.json")
    end
  end

  # Drives one case the way a lead session does: prepare, then every run that
  # `review next` would list, until none is due. With a reviewer it calls the
  # model for a missing response; without one it only replays saved ones.
  class CaseRun
    # checks: the checks the reviewer may be called for; nil for every check.
    def initialize(kase, out:, round:, arm:, reviewer: nil, checks: nil) # rubocop:disable Metrics/ParameterLists
      @checks = checks
      @kase = kase
      @out = out
      @round = round
      @arm = arm
      @reviewer = reviewer
    end

    # Yields the Verdict, with the case's bundle still on disk.
    def call
      Dir.mktmpdir("pr-review-case-") do |dir|
        bundle = Fixture.build(@kase, dir, logic_runs: ARMS.fetch(@arm))
        drive(Review::Plan.new(bundle))
        yield Review::Verdict.new(bundle)
      end
    end

    private

    def drive(plan)
      loop do
        pending = Review::Plan.new(plan.bundle).pending
        answered = pending.filter_map { |run| (record = record(plan, run)) && [run, record] }
        break if answered.empty?

        answered.each { |run, record| File.write(plan.path(run), Prompt.json(record["response"])) }
      end
    end

    def record(plan, run)
      path = RawPath.for(@out, @round, @kase, run)
      return JSON.parse(File.read(path)) if File.exist?(path)
      return unless @reviewer && (@checks.nil? || @checks.include?(run.check))

      result = @reviewer.call(SYSTEM_PROMPT, Prompt.user(plan, run, @kase))
      result && save(path, run, result)
    end

    def save(path, run, result) # rubocop:disable Metrics/AbcSize
      record = { "case" => @kase.id, "check" => run.check, "run" => run.number, "models" => result["modelUsage"]&.keys,
                 "duration_ms" => result["duration_ms"], "cost_usd" => result["total_cost_usd"],
                 "usage" => result["usage"]&.slice(*ClaudeReviewer::USAGE_KEYS), "is_error" => result["is_error"],
                 "response" => result["result"] }
      FileUtils.mkdir_p(File.dirname(path))
      File.write(path, JSON.pretty_generate(record))
      warn "r#{@round} #{@kase.id} #{run.check}.#{run.number}: $#{format("%.3f", record["cost_usd"].to_f)}"
      record
    end
  end

  # The `review` command: runs the multi arm, which makes every call the
  # single arm needs too.
  class Runner
    def initialize(out:, rounds:, cases:, jobs:, reviewer:, set: "fixtures", checks: nil) # rubocop:disable Metrics/ParameterLists
      @checks = checks
      @out = out
      @set = set
      @rounds = rounds
      @cases = cases
      @jobs = jobs
      @reviewer = reviewer
    end

    def call
      record_inputs
      queue = Queue.new
      (1..@rounds).each { |round| @cases.each { |kase| queue << [round, kase] } }
      Array.new(@jobs) { Thread.new { work(queue) } }.each(&:join)
    end

    private

    # DIR/inputs.json: SHA-256 of the template, the guidance and each case, so a
    # later run can tell what changed.
    def record_inputs # rubocop:disable Metrics/AbcSize
      sha = ->(text) { Digest::SHA256.hexdigest(text) }
      inputs = { algorithm: "SHA-256", model: @reviewer.label, set: @set, checks: @checks,
                 template: sha.call(File.read(TEMPLATE)),
                 guidance: GUIDANCE.to_h { |path| [path, sha.call(File.read(File.join(REPO, path)))] },
                 cases: @cases.to_h { |kase| [kase.id, sha.call(JSON.generate(kase.digest_data))] } }
      FileUtils.mkdir_p(@out)
      File.write(File.join(@out, "inputs.json"), "#{JSON.pretty_generate(inputs)}\n")
    end

    def work(queue)
      until (item = pop(queue)).nil?
        round, kase = item
        run_case(round, kase)
      end
    end

    def run_case(round, kase)
      CaseRun.new(kase, out: @out, round:, arm: "multi", reviewer: @reviewer, checks: @checks).call { nil }
    rescue StandardError => e
      warn "r#{round} #{kase.id}: #{e.message}"
    end

    def pop(queue)
      queue.pop(true)
    rescue ThreadError
      nil
    end
  end

  # The `score` command: replays the saved responses through the gem's
  # verdict code per arm and writes DIR/scores.json.
  class Scoring
    # Scores the cases the run recorded in DIR/inputs.json: its set, narrowed
    # to the case ids it ran. A run from before sets existed used the fixtures.
    def initialize(out)
      @out = out
      inputs = File.join(out, "inputs.json")
      recorded = File.exist?(inputs) ? JSON.parse(File.read(inputs)) : {}
      @set = recorded.fetch("set", "fixtures")
      ids = recorded["cases"]&.keys
      @cases = Case.set(@set).select { |kase| ids.nil? || ids.include?(kase.id) }
    end

    def call # rubocop:disable Metrics/AbcSize
      rounds = Dir.glob(File.join(@out, "raw", "r*")).map { |dir| File.basename(dir).delete_prefix("r").to_i }.sort
      by_arm = ARMS.keys.to_h { |arm| [arm, rounds.to_h { |round| [round, scores(arm, round)] }] }
      File.write(File.join(@out, "scores.json"), "#{JSON.pretty_generate(summary(by_arm))}\n")
      puts Report.new(by_arm, costs).to_markdown
    end

    private

    def scores(arm, round)
      @cases.map do |kase|
        CaseRun.new(kase, out: @out, round:, arm:).call { |verdict| Score.new(kase, verdict).tap(&:to_h) }
      end
    end

    def summary(by_arm)
      { set: @set, costs:, arms: by_arm.transform_values do |rounds|
        rounds.transform_values do |scores|
          tally = Tally.new(scores)
          { verdicts_correct: tally.verdicts_correct, logic_found: tally.logic_found,
            expected_found: tally.expected_found, expected_located: tally.expected_located,
            known_found: tally.known_found, false_blocks: tally.false_blocks,
            near_miss_flags: tally.near_miss_flags, rule_flags: tally.rule_flags,
            checks: MODEL_CHECKS.to_h { |check| [check, tally.check(check).to_h] }, cases: scores.map(&:to_h) }
        end
      end }
    end

    # Cost of the shared calls and of the extra logic runs of multi.
    def costs # rubocop:disable Metrics/AbcSize
      records = Dir.glob(File.join(@out, "raw", "**", "*.json")).map { |path| [path, JSON.parse(File.read(path))] }
      multi, shared = records.partition { |path, _| path.include?("/multi/") }
      sum = ->(list) { list.sum { |_, record| record["cost_usd"].to_f }.round(2) }
      { calls: records.size, shared_usd: sum.call(shared), multi_extra_usd: sum.call(multi),
        total_usd: sum.call(records) }
    end
  end

  # Markdown tables for the results README.
  class Report
    def initialize(by_arm, costs)
      @by_arm = by_arm
      @costs = costs
    end

    def to_markdown
      [summary_table, "", check_table, "", "Cost: #{@costs}"].join("\n")
    end

    private

    def columns
      @by_arm.flat_map { |arm, rounds| rounds.map { |round, scores| ["#{arm} r#{round}", Tally.new(scores)] } }
    end

    def summary_table # rubocop:disable Metrics/AbcSize, Metrics/MethodLength
      rows = { "Verdict correct" => ->(tally) { pair(tally.verdicts_correct) },
               "Logic bugs found" => ->(tally) { pair(tally.logic_found) },
               "Expected findings at their lines" => ->(tally) { pair(tally.expected_found) },
               "The same, at any severity" => ->(tally) { pair(tally.expected_located) },
               "Known should/nit problems found" => ->(tally) { pair(tally.known_found) },
               "False blocks" => lambda { |tally|
                 tally.false_blocks.join(", ").then do |text|
                   text.empty? ? "none" : text
                 end
               },
               "Near misses flagged" => ->(tally) { tally.near_miss_flags.size },
               "Business-rule gaps at near misses" => ->(tally) { tally.rule_flags.size } }
      table(["Measure", *columns.map(&:first)], rows.map do |label, cell|
        [label, *columns.map do |_, tally|
          cell.call(tally)
        end]
      end)
    end

    def check_table
      rows = MODEL_CHECKS.map do |check|
        [check, *columns.map do |_, tally|
          row = tally.check(check)
          "#{row.tp}/#{row.fp}/#{row.fn}/#{row.invalid} P #{row.precision || "-"} R #{row.recall || "-"}"
        end]
      end
      table(["Check (TP/FP/FN/invalid)", *columns.map(&:first)], rows)
    end

    def pair(values) = values.join("/")

    def table(header, rows)
      [header, header.map { "---" }, *rows].map { |cells| "| #{cells.join(" | ")} |" }.join("\n")
    end
  end

  # The `estimate` command: prompt sizes and a cost range for a set, with no
  # model call. The rates come from the 2026-12-08 fixture run (Opus, medium
  # effort): cost divided by prompt characters, output included. `fresh` is its
  # first round, `cached` its second, which reread the prompt cache.
  class Estimate
    USD_PER_1K_CHARS = { fresh: 0.0032, cached: 0.0013 }.freeze
    EXTRA_LOGIC_RUNS = ARMS.fetch("multi") - ARMS.fetch("single")

    # One case: its model calls with one logic run, and their prompt characters.
    Row = Data.define(:id, :calls, :chars, :logic_chars)

    def initialize(cases, rounds:, checks: nil)
      @rounds = rounds
      @checks = checks
      @rows = cases.map { |kase| row(kase) }
    end

    def to_markdown
      lines = @rows.map { |row| "| `#{row.id}` | #{row.calls} | #{row.chars} | #{row.logic_chars} |" }
      ["| Case | Calls (single) | Prompt characters | Of which one logic run |", "| --- | --- | --- | --- |", *lines,
       "", "#{@rounds} round(s), #{@rows.size} cases:",
       "- single: #{calls(0)} calls, #{range(chars(0))}",
       "- multi, when every case takes all #{ARMS.fetch("multi")} logic runs: #{calls(EXTRA_LOGIC_RUNS)} calls, " \
       "#{range(chars(EXTRA_LOGIC_RUNS))}",
       "The low end has every round after the first reread the prompt cache; the high end has none do."].join("\n")
    end

    private

    def row(kase) # rubocop:disable Metrics/AbcSize
      Dir.mktmpdir("pr-review-estimate-") do |dir|
        plan = Review::Plan.new(Fixture.build(kase, dir, logic_runs: 1))
        runs = plan.runs.select { |run| @checks.nil? || @checks.include?(run.check) }
        sizes = runs.to_h { |run| [run.check, SYSTEM_PROMPT.size + Prompt.user(plan, run, kase).size] }
        Row.new(id: kase.id, calls: sizes.size, chars: sizes.values.sum, logic_chars: sizes.fetch(LOGIC, 0))
      end
    end

    def calls(extra) = @rounds * @rows.sum { |row| row.calls + extra }
    def chars(extra) = @rows.sum { |row| row.chars + (extra * row.logic_chars) }

    def range(chars)
      fresh, cached = USD_PER_1K_CHARS.values_at(:fresh, :cached).map { |rate| chars / 1000.0 * rate }
      format("$%<low>.2f to $%<high>.2f", low: fresh + ((@rounds - 1) * cached), high: @rounds * fresh)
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
      when "prompt" then print_prompt(*argv.first(2))
      when "estimate"
        puts Estimate.new(Case.set(options[:set]), rounds: options[:runs], checks: options[:checks]).to_markdown
      else abort "usage: run.rb review|score|prompt|estimate (see the file header)"
      end
    end

    def self.parse(argv) # rubocop:disable Metrics/AbcSize
      options = { model: "opus", effort: "medium", jobs: 4, runs: 2, cases: nil, out: nil, set: "fixtures" }
      OptionParser.new do |parser|
        %i[model effort out set].each { |key| parser.on("--#{key} VALUE") { |value| options[key] = value } }
        parser.on("--jobs N", Integer) { |value| options[:jobs] = value }
        parser.on("--runs N", Integer) { |value| options[:runs] = value }
        parser.on("--max-usd N", Float) { |value| options[:max_usd] = value }
        parser.on("--cases IDS", Array) { |value| options[:cases] = value }
        parser.on("--checks NAMES", Array) { |value| options[:checks] = value }
      end.parse!(argv)
      options
    end

    def self.review(options) # rubocop:disable Metrics/AbcSize
      abort "--out DIR is required" unless options[:out]
      cases = Case.set(options[:set])
      cases = cases.select { |kase| options[:cases].include?(kase.id) } if options[:cases]
      out = File.expand_path(options[:out])
      reviewer = ClaudeReviewer.new(model: options[:model], effort: options[:effort])
      reviewer = CappedReviewer.new(reviewer, cap: options[:max_usd], spent: spent(out)) if options[:max_usd]
      Runner.new(out:, rounds: options[:runs], cases:, jobs: options[:jobs],
                 set: options[:set], checks: options[:checks], reviewer:).call
    end

    # What the saved responses in a results folder cost so far.
    def self.spent(out)
      Dir.glob(File.join(out, "raw", "**", "*.json")).sum { |path| JSON.parse(File.read(path))["cost_usd"].to_f }
    end

    def self.print_prompt(case_id, check)
      kase = Case.set("all").find { |candidate| candidate.id == case_id } or abort "no case #{case_id}"
      Dir.mktmpdir("pr-review-prompt-") do |dir|
        plan = MyRubyCodingAgents::Review::Plan.new(Fixture.build(kase, dir, logic_runs: 3))
        run = plan.runs.find { |candidate| candidate.check == check } or abort "no check #{check}"
        puts SYSTEM_PROMPT, "\n----- user -----\n", Prompt.user(plan, run, kase)
      end
    end
  end
end

PrReview::CLI.run(ARGV) if $PROGRAM_NAME == __FILE__
