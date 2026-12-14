# frozen_string_literal: true

require "fileutils"
require "json"
require "open3"
require "tmpdir"

# Git repositories and check results for the review tests.
module ReviewHelpers
  # A clone with origin/main, so the default base resolves, checked out on a
  # branch named change.
  def review_repo(dir, base_files: { "README.md" => "hello\n" })
    origin = File.join(dir, "origin")
    write_files(origin, base_files)
    git(origin, "init", "-q", "-b", "main")
    commit_all(origin, "Initial commit")
    clone = File.join(dir, "work")
    git(dir, "clone", "-q", origin, clone)
    git(clone, "checkout", "-q", "-b", "change")
    clone
  end

  def write_files(root, files)
    files.each do |path, text|
      FileUtils.mkdir_p(File.dirname(File.join(root, path)))
      File.write(File.join(root, path), text)
    end
  end

  def commit_all(root, message)
    git(root, "add", "-A")
    git(root, "-c", "user.name=Test", "-c", "user.email=test@example.com", "commit", "-q", "-m", message)
  end

  def git(dir, *args)
    out, err, status = Open3.capture3("git", *args, chdir: dir)
    raise "git #{args.join(" ")}: #{err}" unless status.success?

    out
  end

  def finding_hash(path: "app/a.rb", line: 3, severity: "blocker", rule: nil)
    { "path" => path, "line" => line, "severity" => severity, "problem" => "breaks",
      "failure_scenario" => "a user sees an error", "evidence" => "x = 1", "rule" => rule }
  end

  def result_hash(check, run: 1, findings: [])
    status = findings.any? { |finding| finding["severity"] == "blocker" } ? "fail" : "pass"
    { "check" => check, "run" => run, "status" => status, "summary" => "#{check} done", "findings" => findings }
  end

  # Writes a result file into the bundle's results folder.
  def write_result(bundle, check, run: 1, findings: [])
    File.write(bundle.result_path(check, run), JSON.generate(result_hash(check, run:, findings:)))
  end

  # A bundle written straight from data, without git.
  def fake_bundle(dir, total: 10, # rubocop:disable Metrics/ParameterLists
                  limit: 150, guidance: ["guidance/docs/design-checklist.md"], hits: [],
                  change_types: ["payments"], logic_runs: 3, size_mode: "gate")
    config = MyRubyCodingAgents::Review::Config::DEFAULTS.merge(
      "size_limit" => limit, "size_mode" => size_mode, "logic_runs" => logic_runs, "safety_change_types" => change_types
    )
    data = { "root" => dir, "title" => "Fix totals", "base" => "b" * 40, "head" => "a" * 40,
             "size" => { "additions" => total, "deletions" => 0, "total" => total, "limit" => limit },
             "safety_hits" => hits, "guidance" => guidance, "config" => config }
    MyRubyCodingAgents::Review::Bundle.write(File.join(dir, "tmp/pr-review/x"), data:, files: {})
  end

  # Writes a passing result for every model check run due.
  def pass_all(bundle)
    MyRubyCodingAgents::Review::Plan.new(bundle).pending.each { |run| write_result(bundle, run.check, run: run.number) }
  end
end
