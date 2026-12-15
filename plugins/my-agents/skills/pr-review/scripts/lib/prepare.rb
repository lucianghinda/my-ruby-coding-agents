# frozen_string_literal: true

require "time"

module MyRubyCodingAgents
  module Review
    # Deterministic prep: reads the change, the config and the guidance files,
    # works out the size and the safety path hits, and writes the bundle.
    # Runs only read-only git and gh commands.
    class Prepare
      # Where bundles go by default, under the repository root. A .gitignore
      # in it keeps every bundle out of commits.
      DEFAULT_DIR = "tmp/pr-review"
      # Guidance kept in the notes folder, read before the repository's copy.
      NOTES_GUIDANCE = ["design-checklist.md", "rails-risk-checklists.md"].freeze

      # fallback is a folder with copies of NOTES_GUIDANCE, or nil. A copy is
      # read only when neither the notes folder nor the repository has that file.
      def initialize(root:, runner: Git::RUNNER, notes: ENV.fetch("NOTES_FOLDER", ""), fallback: nil)
        @git = Git.new(File.expand_path(root), runner:)
        @root = @git.root
        @notes = notes
        @fallback = fallback
      end

      # Writes the bundle for pull request pr_number, or for local commits from
      # base to HEAD. title and description replace the ones read. out is the
      # bundle folder. Returns the Bundle.
      def call(pr_number: nil, base: nil, title: nil, description: nil, out: nil)
        change = read_change(pr_number, base, title, description)
        config = Config.parse(@git.try("git", "show", "#{change.base}:#{Config::FILE}"))
        guidance = guidance_files(change.base, config)
        dir = out ? File.expand_path(out, @root) : default_dir(change)
        Bundle.write(dir, data: data(change, config, guidance.keys), files: files(change, guidance))
      end

      private

      def read_change(pr_number, base, title, description)
        source = Source.new(@git)
        change = pr_number ? source.pull_request(pr_number) : source.local(base:)
        change = change.with(title:) if title
        description ? change.with(description:) : change
      end

      def default_dir(change)
        parent = File.join(@root, DEFAULT_DIR)
        FileUtils.mkdir_p(parent)
        File.write(File.join(parent, ".gitignore"), "*\n")
        File.join(parent, change.pr ? "pr-#{change.pr}" : change.head[0, 12])
      end

      def data(change, config, guidance)
        { "created_at" => Time.now.utc.iso8601, "root" => @root, "pr" => change.pr, "base" => change.base,
          "head" => change.head, "title" => change.title, "dirty" => dirty?,
          "size" => { "additions" => change.additions, "deletions" => change.deletions, "total" => change.size,
                      "limit" => config.size_limit },
          "files" => change.files.map(&:to_h), "safety_hits" => safety_hits(change, config),
          "guidance" => guidance, "config" => config.to_h }
      end

      def files(change, guidance)
        { Bundle::DESCRIPTION => "# #{change.title}\n\n#{change.description.to_s.strip}\n",
          Bundle::DIFF => change.diff, **guidance }
      end

      # Each changed path (both sides of a rename) that a safety pattern matches.
      def safety_hits(change, config)
        change.files.flat_map(&:paths).uniq.filter_map do |path|
          pattern = config.safety_pattern(path)
          { "path" => path, "pattern" => pattern } if pattern
        end
      end

      # Bundle path => text. Repository guidance comes from the base commit,
      # so a change cannot rewrite the rules it is checked against.
      def guidance_files(base, config)
        repo = (Config::GUIDANCE + config.guidance).uniq.filter_map do |path|
          text = @git.try("git", "show", "#{base}:#{path}")
          ["guidance/#{path}", text] if text
        end
        found = (notes_guidance + repo).to_h
        found.merge(fallback_guidance(found.keys.map { |path| File.basename(path) }))
      end

      def fallback_guidance(found_names)
        return {} unless @fallback

        (NOTES_GUIDANCE - found_names).filter_map do |name|
          path = File.join(@fallback, name)
          ["guidance/plugin/#{name}", File.read(path)] if File.file?(path)
        end.to_h
      end

      def notes_guidance
        return [] if @notes.empty?

        NOTES_GUIDANCE.filter_map do |name|
          path = File.join(@notes, "context", name)
          ["guidance/notes/#{name}", File.read(path)] if File.file?(path)
        end
      end

      def dirty?
        !@git.run("git", "status", "--porcelain", "--untracked-files=no").strip.empty?
      end
    end
  end
end
