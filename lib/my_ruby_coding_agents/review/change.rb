# frozen_string_literal: true

require "json"

module MyRubyCodingAgents
  module Review
    # One changed file. old_path is the path before a rename, else nil.
    # A binary file counts 0 added and 0 deleted lines.
    FileChange = Data.define(:path, :old_path, :additions, :deletions) do
      def paths = [path, old_path].compact

      def to_h = { "path" => path, "old_path" => old_path, "additions" => additions, "deletions" => deletions }
    end

    # What a review looks at: the title and description, the base and head
    # commits, the diff, and the changed files. pr is the pull request
    # number, or nil for a local branch.
    Change = Data.define(:title, :description, :base, :head, :diff, :files, :pr) do
      def additions = files.sum(&:additions)
      def deletions = files.sum(&:deletions)
      def size = additions + deletions
    end

    # Reads a Change from local commits or from a pull request.
    class Source
      def initialize(git)
        @git = git
      end

      # The commits from the merge base of base (default: origin's default
      # branch) to HEAD. The title is the last commit's subject; the
      # description is every commit message.
      def local(base: nil) # rubocop:disable Metrics/AbcSize
        head = @git.run("git", "rev-parse", "HEAD").strip
        base = @git.run("git", "merge-base", base.nil? ? default_branch : base, head).strip
        raise Error, "no commits between #{base} and HEAD" if base == head

        messages = @git.run("git", "log", "--reverse", "--format=%B%x00", "#{base}..#{head}").split("\0")
                       .map(&:strip).reject(&:empty?)
        Change.new(title: messages.last.lines.first.strip, description: messages.join("\n\n"),
                   base:, head:, diff: @git.run("git", "diff", "-M", base, head), files: numstat(base, head), pr: nil)
      end

      # A pull request through read-only gh calls. Its head commit must be
      # checked out, because the checks read the code from this folder.
      def pull_request(number) # rubocop:disable Metrics/AbcSize
        data = JSON.parse(@git.run("gh", "pr", "view", number.to_s, "--json", "title,body,baseRefOid,headRefOid,files"))
        check_checkout(number, data.fetch("headRefOid"))
        files = data.fetch("files").map do |file|
          FileChange.new(path: file.fetch("path"), old_path: nil, additions: file.fetch("additions"),
                         deletions: file.fetch("deletions"))
        end
        Change.new(title: data.fetch("title"), description: data.fetch("body"),
                   base: data.fetch("baseRefOid"), head: data.fetch("headRefOid"),
                   diff: @git.run("gh", "pr", "diff", number.to_s), files:, pr: number)
      end

      private

      def default_branch
        branch = @git.try("git", "rev-parse", "--abbrev-ref", "origin/HEAD")
        raise Error, "cannot tell origin's default branch; pass --base" unless branch

        branch.strip
      end

      def check_checkout(number, head)
        return if @git.run("git", "rev-parse", "HEAD").strip == head

        raise Error, "HEAD is not pull request ##{number}'s head commit #{head}; check it out first " \
                     "(gh pr checkout #{number}), since the checks read its code from this folder"
      end

      # `git diff --numstat -z` prints "added<TAB>deleted<TAB>path<NUL>", or
      # for a rename "added<TAB>deleted<TAB><NUL>old<NUL>new<NUL>".
      def numstat(base, head)
        fields = @git.run("git", "diff", "--numstat", "-z", "-M", base, head).split("\0")
        files = []
        until fields.empty?
          added, deleted, path = fields.shift.split("\t", 3)
          old_path, path = fields.shift(2) if path.empty?
          files << FileChange.new(path:, old_path:, additions: added.to_i, deletions: deleted.to_i)
        end
        files
      end
    end
  end
end
