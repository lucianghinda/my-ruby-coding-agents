# frozen_string_literal: true

# Runs the debugger eval and scores it.
#
#   ruby evaluation/debugger/run.rb debug --out DIR [--rounds 2] [--arms debugger,plain] [--cases IDS]
#                                        [--cap 8] [--call-cap 1.5] [--jobs 2]
#   ruby evaluation/debugger/run.rb score DIR
#   ruby evaluation/debugger/run.rb prompt CASE_ID [ARM]
#
# Each run is one `claude -p` session with Read, Grep, Glob, Edit, Write and a
# list of Bash commands, in a fresh copy of the case repository in a temp
# folder. The `debugger` arm adds the debugger template to Claude Code's
# system prompt; the `plain` arm adds nothing. Both get the same user prompt.
# After the session the hidden checks run in that folder. Each record goes to
# DIR/raw/r<N>/<case>--<arm>.json; a saved record is skipped, so a stopped run
# resumes. The run stops before a call that could pass the total cap.

require "digest"
require "optparse"
require_relative "debugger"

module Debugger
  ARMS = %w[debugger plain].freeze
  ALLOWED_BASH = %w[ruby git ls cat head tail grep wc diff echo printf sort mkdir cp].freeze

  # One agentic `claude -p` session in a workspace.
  class ClaudeSession
    TIMEOUT_SECONDS = 900

    attr_reader :call_cap

    def initialize(model:, effort:, call_cap:)
      @model = model
      @effort = effort
      @call_cap = call_cap
    end

    def label = "#{@model} (#{@effort})"

    # Returns [events, result event].
    def call(workspace, arm, prompt)
      out, err, status = run(command(arm), prompt, workspace)
      events = out.lines.filter_map { |line| JSON.parse(line) if line.start_with?("{") }
      result = events.reverse.find { _1["type"] == "result" }
      raise "claude failed (#{status&.exitstatus}): #{err.lines.last(3).join}" unless result

      [events, result]
    end

    private

    def command(arm)
      command = ["claude", "-p", "--model", @model, "--effort", @effort, "--tools", "Read,Grep,Glob,Edit,Write,Bash",
                 "--allowedTools", *ALLOWED_BASH.map { "Bash(#{_1}:*)" }, "Read", "Grep", "Glob",
                 "--disallowedTools", "Bash(git push:*)", "--permission-mode", "acceptEdits",
                 "--strict-mcp-config", "--disable-slash-commands", "--no-session-persistence",
                 "--setting-sources", "project", "--max-budget-usd", @call_cap.to_s,
                 "--output-format", "stream-json", "--verbose"]
      system_prompt = Prompt.system(arm)
      system_prompt ? command + ["--append-system-prompt", system_prompt] : command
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

  # One case in one arm and round: build, let the model work, run the checks, save.
  class CaseRun
    def initialize(kase, arm:, round:, out:, session:)
      @kase = kase
      @arm = arm
      @round = round
      @out = out
      @session = session
    end

    def path = File.join(@out, "raw", "r#{@round}", "#{@kase.id}--#{@arm}.json")

    # Returns the saved record.
    def call
      Dir.mktmpdir("debugger-run-") do |tmp|
        workspace = File.join(tmp, "repo")
        base = Workspace.build(@kase, workspace)
        events, result = @session.call(workspace, @arm, Prompt.user(@kase))
        checks = Checks.call(@kase, workspace)
        Workspace.git(workspace, "add", "-A")
        save(record(workspace, base, events, result).merge("checks" => checks))
      end
    end

    private

    def record(workspace, base, events, result) # rubocop:disable Metrics/AbcSize
      { "case" => @kase.id, "arm" => @arm, "round" => @round, "model" => @session.label,
        "cost_usd" => result["total_cost_usd"], "duration_ms" => result["duration_ms"],
        "num_turns" => result["num_turns"], "is_error" => result["is_error"], "subtype" => result["subtype"],
        "culprit_id" => (Workspace.commit_for(workspace, @kase.culprit) if @kase.culprit),
        "bisect_left_open" => File.exist?(File.join(workspace, ".git", "BISECT_LOG")),
        "new_test_red_on_base" => BaseRun.new(workspace, base).call,
        "diff" => Scrub.text(Workspace.git(workspace, "diff", "--cached", base), workspace),
        "response" => Scrub.text(result["result"].to_s, workspace), "trace" => Trace.from_events(events, workspace) }
    end

    def save(record)
      FileUtils.mkdir_p(File.dirname(path))
      File.write(path, "#{JSON.pretty_generate(record)}\n")
      warn "r#{@round} #{@kase.id} #{@arm}: $#{format("%.3f", record["cost_usd"].to_f)}"
      record
    end
  end

  # The model's new or changed test files, run against the code as it was
  # before the session: true when they fail there, nil when no test changed.
  # Reads the changes from the index, so stage them first.
  class BaseRun
    def initialize(workspace, base)
      @workspace = workspace
      @base = base
    end

    def call
      tests = changed_tests
      return if tests.empty?

      Dir.mktmpdir("debugger-base-") do |dir|
        Workspace.git(@workspace, "archive", "--format=tar", "-o", File.join(dir, "base.tar"), @base)
        system("tar", "-xf", File.join(dir, "base.tar"), "-C", dir, exception: true)
        tests.each { copy(_1, dir) }
        !Ruby.run(dir, "bin/test", *tests).first
      end
    end

    private

    def changed_tests
      Workspace.git(@workspace, "diff", "--cached", "--name-only", "--diff-filter=AM", @base).lines.map(&:strip)
               .grep(%r{\Atest/.*\.rb\z})
    end

    def copy(path, dir)
      FileUtils.mkdir_p(File.dirname(File.join(dir, path)))
      FileUtils.cp(File.join(@workspace, path), File.join(dir, path))
    end
  end

  # The `debug` command.
  class Runner
    def initialize(out:, runs:, jobs:, cap:, session:)
      @out = out
      @runs = runs
      @jobs = jobs
      @cap = cap
      @session = session
      @lock = Mutex.new
    end

    def call # rubocop:disable Metrics/AbcSize
      @spent = Dir.glob(File.join(@out, "raw", "**", "*.json")).sum { JSON.parse(File.read(_1))["cost_usd"].to_f }
      queue = Queue.new
      @runs.reject { File.exist?(_1.path) }.each { queue << _1 }
      Array.new(@jobs) { Thread.new { work(queue) } }.each(&:join)
      warn format("spent $%<spent>.2f of $%<cap>.2f", spent: @spent, cap: @cap)
    end

    private

    def work(queue)
      while (run = pop(queue)) && reserve
        cost = begin
          run.call["cost_usd"].to_f
        rescue StandardError => e
          warn "#{run.path}: #{e.message}"
          @session.call_cap
        end
        @lock.synchronize { @spent += cost - @session.call_cap }
      end
    end

    # Counts a call at its cap until it reports its cost, so parallel calls
    # cannot pass the total cap. A failed call stays counted at its cap.
    def reserve
      @lock.synchronize do
        if @spent + @session.call_cap > @cap
          warn "stopping: the next call could pass the $#{@cap} cap"
          return false
        end
        @spent += @session.call_cap
      end
    end

    def pop(queue)
      queue.pop(true)
    rescue ThreadError
      nil
    end
  end

  # The `score` command: scores every saved record and writes DIR/scores.json.
  class Scoring
    MEASURES = %w[root_cause_found culprit_found fixed symptom_only test_first red_before_fix
                  new_test_red_on_base bisected].freeze

    def initialize(out)
      @out = out
      @cases = Case.all.to_h { [_1.id, _1] }
    end

    def call
      scores = Dir.glob(File.join(@out, "raw", "r*", "*.json")).sort.map do |path|
        record = JSON.parse(File.read(path))
        Score.new(@cases.fetch(record["case"]), record).to_h
      end
      File.write(File.join(@out, "scores.json"), "#{JSON.pretty_generate(scores)}\n")
      puts table(scores), "", totals(scores)
    end

    private

    # One row per measure, one column per arm: how many runs met it, of the runs it applies to.
    def table(scores)
      arms = scores.map { _1["arm"] }.uniq.sort
      by_arm = scores.group_by { _1["arm"] }
      rows = MEASURES.map { |measure| [measure, *arms.map { |arm| count(by_arm.fetch(arm), measure) }] }
      [["Measure", *arms], ["---"] * (arms.size + 1), *rows].map { "| #{_1.join(" | ")} |" }.join("\n")
    end

    def count(scores, measure)
      scored = scores.reject { _1[measure].nil? }
      "#{scored.count { _1[measure] }}/#{scored.size}"
    end

    def totals(scores)
      scores.group_by { _1["arm"] }.sort.map do |arm, list|
        format("%<arm>s: $%<cost>.2f over %<runs>d runs, %<turns>d turns", arm:, cost: list.sum { _1["cost_usd"] },
                                                                           runs: list.size,
                                                                           turns: list.sum { _1["turns"].to_i })
      end.join("\n")
    end
  end

  # Command line entry point.
  module CLI
    module_function

    def run(argv)
      command = argv.shift
      options = parse(argv)
      case command
      when "debug" then debug(options)
      when "score" then Scoring.new(argv.fetch(0)).call
      when "prompt" then print_prompt(*argv.first(2))
      else abort "usage: run.rb debug|score|prompt (see the file header)"
      end
    end

    def parse(argv) # rubocop:disable Metrics/AbcSize, Metrics/MethodLength
      agent = MyRubyCodingAgents::Agent.load(TEMPLATE, models: MyRubyCodingAgents::Templates.models)
      options = { model: agent.claude_model, effort: agent.claude_effort, jobs: 2, rounds: 2, cap: 8.0,
                  call_cap: 1.5, arms: ARMS, cases: nil, out: nil }
      OptionParser.new do |parser|
        %i[model effort out].each { |key| parser.on("--#{key} VALUE") { options[key] = _1 } }
        %i[jobs rounds].each { |key| parser.on("--#{key} N", Integer) { options[key] = _1 } }
        parser.on("--cap USD", Float) { options[:cap] = _1 }
        parser.on("--call-cap USD", Float) { options[:call_cap] = _1 }
        %i[arms cases].each { |key| parser.on("--#{key} LIST", Array) { options[key] = _1 } }
      end.parse!(argv)
      options
    end

    def debug(options) # rubocop:disable Metrics/AbcSize
      abort "--out DIR is required" unless options[:out]
      out = File.expand_path(options[:out])
      session = ClaudeSession.new(model: options[:model], effort: options[:effort], call_cap: options[:call_cap])
      cases = Case.all.select { options[:cases].nil? || options[:cases].include?(_1.id) }
      record_inputs(out, session, cases)
      runs = (1..options[:rounds]).flat_map do |round|
        cases.flat_map { |kase| options[:arms].map { CaseRun.new(kase, arm: _1, round:, out:, session:) } }
      end
      Runner.new(out:, runs:, jobs: options[:jobs], cap: options[:cap], session:).call
    end

    # DIR/inputs.json: SHA-256 of the template and each case, so a later run can tell what changed.
    def record_inputs(out, session, cases)
      sha = ->(path) { Digest::SHA256.file(path).hexdigest }
      inputs = { algorithm: "SHA-256", model: session.label, template: sha.call(TEMPLATE),
                 cases: cases.to_h { [_1.id, sha.call(File.join(_1.dir, "case.yml"))] } }
      FileUtils.mkdir_p(out)
      File.write(File.join(out, "inputs.json"), "#{JSON.pretty_generate(inputs)}\n")
    end

    def print_prompt(case_id, arm = "debugger")
      kase = Case.all.find { _1.id == case_id } or abort "no case #{case_id}"
      puts "----- appended system prompt (#{arm}) -----", Prompt.system(arm) || "(none)",
           "----- user -----", Prompt.user(kase)
    end
  end
end

Debugger::CLI.run(ARGV) if $PROGRAM_NAME == __FILE__
