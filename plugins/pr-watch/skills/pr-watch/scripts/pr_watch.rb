#!/usr/bin/env ruby
# frozen_string_literal: true

# Watches your open pull requests and reports what changed since the last run:
# new comments, reviews and review-thread replies from other people, CI turning
# red or green, merge conflicts, review decisions, commits pushed by someone
# else, and pull requests that were merged or closed.
#
#   ruby pr_watch.rb [--notify] [--json] [--search "org:acme"] [--state FILE]
#
# The first run only records what is there. It reads GitHub with the `gh` CLI
# and never writes to GitHub. Standard library only; runs on Ruby 2.6 and later.

require "json"
require "open3"
require "optparse"
require "fileutils"

# The watcher: Fetch reads GitHub, Snapshot keeps what others did, Diff turns
# two snapshots into events, and Report prints and notifies.
module PrWatch
  FAILING = %w[FAILURE ERROR].freeze

  # Reads every open pull request you authored with `gh api graphql`, page by page.
  module Fetch
    QUERY = <<~GRAPHQL
      query($q: String!, $after: String) {
        viewer { login }
        search(query: $q, type: ISSUE, first: 25, after: $after) {
          pageInfo { hasNextPage endCursor }
          nodes { ... on PullRequest {
            url title isDraft mergeable reviewDecision
            repository { nameWithOwner }
            comments(last: 50) { nodes { id url author { login } } }
            reviews(last: 50) { nodes { id url state author { login } } }
            reviewThreads(last: 50) { nodes { comments(last: 20) { nodes { id url author { login } } } } }
            commits(last: 1) { nodes { commit { oid author { user { login } }
              statusCheckRollup { state contexts(first: 100) { nodes {
                __typename
                ... on CheckRun { name conclusion }
                ... on StatusContext { context state }
              } } } } } }
          } }
        }
      }
    GRAPHQL
    MAX_PAGES = 8

    module_function

    def pages(search)
      query = "is:pr is:open author:@me archived:false sort:created-asc #{search}".strip
      result = [page(query, nil)]
      while result.size < MAX_PAGES && result.last.dig("search", "pageInfo", "hasNextPage")
        result << page(query, result.last.dig("search", "pageInfo", "endCursor"))
      end
      result
    end

    def page(query, after)
      args = ["gh", "api", "graphql", "-f", "query=#{QUERY}", "-f", "q=#{query}"]
      args += ["-f", "after=#{after}"] if after
      out, status = Open3.capture2e(*args)
      raise "gh api graphql failed: #{out.strip}" unless status.success?

      JSON.parse(out).fetch("data")
    end
  end

  # Turns GraphQL pages into { url => pull request }, keeping only what other
  # people did, so your own comments and pushes are never reported.
  module Snapshot
    module_function

    def build(pages)
      viewer = pages.first.dig("viewer", "login")
      nodes = pages.flat_map { |page| page.dig("search", "nodes") }.compact
      nodes.each_with_object({}) { |node, all| all[node["url"]] = pull_request(node, viewer) }
    end

    def pull_request(node, viewer)
      commit = node.dig("commits", "nodes", 0, "commit") || {}
      header(node).merge(checks(commit)).merge(
        "comments" => items(node.dig("comments", "nodes"), viewer),
        "reviews" => items(node.dig("reviews", "nodes"), viewer, "state"),
        "replies" => items(thread_comments(node), viewer)
      )
    end

    def header(node)
      { "title" => node["title"], "repo" => node.dig("repository", "nameWithOwner"), "draft" => node["isDraft"],
        "mergeable" => node["mergeable"], "review_decision" => node["reviewDecision"] }
    end

    def checks(commit)
      rollup = commit["statusCheckRollup"] || {}
      { "head" => commit["oid"], "head_author" => commit.dig("author", "user", "login"),
        "ci" => rollup["state"], "failing" => failing(rollup) }
    end

    def thread_comments(node)
      Array(node.dig("reviewThreads", "nodes")).flat_map { |thread| thread.dig("comments", "nodes") }
    end

    def items(nodes, viewer, extra = nil)
      others = Array(nodes).compact.reject { |item| item.dig("author", "login") == viewer }
      others.each_with_object({}) do |item, all|
        all[item["id"]] = { "by" => item.dig("author", "login") || "ghost", "url" => item["url"] }
        all[item["id"]][extra] = item[extra] if extra
      end
    end

    def failing(rollup)
      contexts = Array(rollup.dig("contexts", "nodes")).compact
      red = contexts.select { |check| FAILING.include?(check["conclusion"] || check["state"]) }
      red.map { |check| check["name"] || check["context"] }.sort
    end

    # Keeps the last known mergeability while GitHub still computes it (UNKNOWN).
    def carry_known(old, now)
      now.each do |url, pull|
        pull["mergeable"] = old[url]["mergeable"] if pull["mergeable"] == "UNKNOWN" && old.key?(url)
      end
    end
  end

  # Compares two snapshots and returns one event per change.
  module Diff
    module_function

    # complete is false when the page cap cut the list short; a PR missing
    # from a partial list is not reported as closed.
    def events(old, now, complete: true)
      changed = now.flat_map { |url, pull| old.key?(url) ? changes(url, old[url], pull) : [] }
      return changed unless complete

      closed = (old.keys - now.keys).map { |url| event(url, old[url], "closed", "no longer open (merged or closed)") }
      changed + closed
    end

    def changes(url, was, now)
      [*new_items(url, was, now, "comments", "comment"), *new_items(url, was, now, "replies", "review-thread reply"),
       *new_reviews(url, was, now), *ci(url, was, now), *conflict(url, was, now), *decision(url, was, now),
       *push(url, was, now)]
    end

    def new_items(url, was, now, key, noun)
      fresh = now[key].reject { |id, _| was[key].key?(id) }.values
      return [] if fresh.empty?

      who = fresh.map { |item| item["by"] }.uniq.join(", ")
      [event(url, now, key, "#{fresh.size} new #{noun}#{"s" if fresh.size > 1} from #{who}", fresh.last["url"])]
    end

    def new_reviews(url, was, now)
      now["reviews"].reject { |id, _| was["reviews"].key?(id) }.values.map do |review|
        event(url, now, "review", "review #{words(review["state"])} by #{review["by"]}", review["url"])
      end
    end

    def ci(url, was, now)
      return [] if was["ci"] == now["ci"]
      return [event(url, now, "ci", "CI failing: #{now["failing"].join(", ")}")] if FAILING.include?(now["ci"])
      return [event(url, now, "ci", "CI passing again")] if now["ci"] == "SUCCESS" && was["ci"]

      []
    end

    # Only a change from a known MERGEABLE counts; GitHub reports UNKNOWN first.
    def conflict(url, was, now)
      return [] unless now["mergeable"] == "CONFLICTING" && was["mergeable"] == "MERGEABLE"

      [event(url, now, "conflict", "merge conflict")]
    end

    def decision(url, was, now)
      return [] if now["review_decision"].nil? || now["review_decision"] == was["review_decision"]

      [event(url, now, "decision", "review decision: #{words(now["review_decision"])}")]
    end

    def push(url, was, now)
      return [] if was["head"].nil? || now["head"] == was["head"]
      return [] if now["head_author"].nil? || now["head_author"] == was["head_author"]

      [event(url, now, "push", "new commits by #{now["head_author"]}")]
    end

    def words(value)
      value.to_s.downcase.tr("_", " ")
    end

    def event(url, pull, kind, text, link = nil)
      { "kind" => kind, "repo" => pull["repo"], "title" => pull["title"], "url" => link || url, "pr" => url,
        "text" => text }
    end
  end

  # Prints the events, a first-run summary, and desktop notifications.
  module Report
    module_function

    def show(events, now, first_run, json:)
      return puts(JSON.generate(events)) if json
      return puts("Watching #{now.size} open PRs (#{summary(now)}). Changes show from the next run.") if first_run
      return puts("No changes in #{now.size} open PRs.") if events.empty?

      events.each { |e| puts "#{e["repo"]} — #{e["title"]}: #{e["text"]}\n  #{e["url"]}" }
    end

    def summary(now)
      pulls = now.values
      failing = pulls.count { |pull| FAILING.include?(pull["ci"]) }
      conflicts = pulls.count { |pull| pull["mergeable"] == "CONFLICTING" }
      changes = pulls.count { |pull| pull["review_decision"] == "CHANGES_REQUESTED" }
      "#{failing} with failing CI, #{conflicts} with conflicts, #{changes} with changes requested"
    end

    # macOS osascript, else Linux notify-send. The text goes in as arguments,
    # never as script source.
    def notify(events)
      title = "#{events.size} PR update#{"s" if events.size > 1}"
      body = events.first(3).map { |e| "#{e["repo"]}: #{e["text"]}" }.join("\n")
      if available?("osascript")
        script = ["on run argv", "display notification (item 1 of argv) with title (item 2 of argv)", "end run"]
        system("osascript", *script.flat_map { |line| ["-e", line] }, body, title)
      elsif available?("notify-send")
        system("notify-send", title, body)
      end
    end

    def available?(tool)
      system("which", tool, out: File::NULL, err: File::NULL)
    end
  end

  module_function

  def snapshot(pages)
    Snapshot.build(pages)
  end

  def diff(old, now, complete: true)
    Diff.events(old, now, complete: complete)
  end

  def carry_known(old, now)
    Snapshot.carry_known(old, now)
  end

  def notify(events)
    Report.notify(events)
  end

  def default_state
    base = ENV["XDG_STATE_HOME"].to_s.empty? ? File.join(Dir.home, ".local/state") : ENV["XDG_STATE_HOME"]
    File.join(base, "my-ruby-coding-agents", "pr-watch.json")
  end

  def options(argv)
    opts = { state: default_state, search: "" }
    parser(opts).parse!(argv)
    opts
  end

  def parser(opts)
    OptionParser.new do |o|
      o.banner = "Usage: pr_watch.rb [options]"
      o.on("--state FILE", "Where the last snapshot is kept") { |v| opts[:state] = v }
      o.on("--search TEXT", "Extra GitHub search terms, e.g. org:acme") { |v| opts[:search] = v }
      o.on("--input FILE", "Read GraphQL pages from a JSON file instead of gh (for tests)") { |v| opts[:input] = v }
      o.on("--json", "Print events as JSON") { opts[:json] = true }
      o.on("--notify", "Also show a desktop notification when something changed") { opts[:notify] = true }
    end
  end

  def read_json(path)
    JSON.parse(File.read(path))
  end

  def save(path, now)
    FileUtils.mkdir_p(File.dirname(path))
    File.write(path, JSON.pretty_generate(now))
  end

  def current(opts)
    opts[:input] ? read_json(opts[:input]) : Fetch.pages(opts[:search])
  end

  # False when the page cap stopped the fetch before the last page.
  def complete?(pages)
    !pages.last.dig("search", "pageInfo", "hasNextPage")
  end

  def previous(path)
    File.exist?(path) ? read_json(path) : nil
  end

  # No events on the first run (old is nil): it only records the baseline.
  def events_since(old, now, pages)
    carry_known(old || {}, now)
    old ? diff(old, now, complete: complete?(pages)) : []
  end

  def run(argv)
    opts = options(argv)
    pages = current(opts)
    now = snapshot(pages)
    old = previous(opts[:state])
    events = events_since(old, now, pages)
    save(opts[:state], now)
    Report.show(events, now, old.nil?, json: opts[:json])
    notify(events) if opts[:notify] && !events.empty?
    0
  end
end

if $PROGRAM_NAME == __FILE__
  begin
    exit PrWatch.run(ARGV)
  rescue StandardError => e
    warn "pr_watch: #{e.message}"
    exit 1
  end
end
