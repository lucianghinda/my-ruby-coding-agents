# frozen_string_literal: true

module MyRubyCodingAgents
  # Plans the cleanup of the memory files in the notes folder: a file under
  # an old agent name is renamed to the current name, and each @-import that
  # still names an old file is reported. Notes content is never rewritten.
  class MemoryCleanup
    def initialize(notes)
      context = File.join(File.expand_path(notes), "context")
      @dir = File.join(context, "agents")
      @index = File.join(context, "index.md")
      @renames = Cleanup::RENAMES.to_h { |old, new| [memory(old), memory(new)] }
    end

    # The renames and skips, then the import warnings.
    def steps
      moves = @renames.filter_map { |old, new| move(old, new) }
      moves + warnings(moves)
    end

    private

    def memory(name)
      File.join(@dir, "#{name}.md")
    end

    # File.rename replaces an existing target, so a target that exists, even
    # as a broken link, is a clash.
    def move(old, new)
      return skip(old, "symlink; left in place") if File.symlink?(old)
      return nil unless File.file?(old)
      return skip(old, "#{File.basename(new)} already exists; merge the two files by hand") if taken?(new)

      Cleanup::Step.new(action: :rename, path: old, target: new)
    end

    def taken?(path)
      File.symlink?(path) || File.exist?(path)
    end

    def skip(path, note)
      Cleanup::Step.new(action: :skip, path:, note:)
    end

    # A file that will be renamed is named by its new path, so a dry run and
    # a real run print the same lines.
    def warnings(moves)
      renamed = moves.select { |step| step.action == :rename }.to_h { |step| [step.path, step.target] }
      files = [*Dir.glob("*.md", base: @dir).sort.map { |name| File.join(@dir, name) }, @index]
      files.select { |file| File.file?(file) }.flat_map { |file| stale_imports(file, renamed) }
    end

    def stale_imports(file, renamed)
      imports(file).filter_map do |number, ref|
        old = MemoryImports.resolve(ref, file)
        new = @renames[old]
        next unless new

        note = "imports @#{ref}; #{advice(ref, old, new, renamed)}"
        Cleanup::Step.new(action: :warn, path: "#{renamed.fetch(file, file)}:#{number}", note:)
      end
    end

    # The new name is the fix only when that file is there after the run.
    def advice(ref, old, new, renamed)
      name = File.basename(new)
      return "change it to @#{ref.delete_suffix(File.basename(old))}#{name}" if renamed[old] || File.file?(new)

      "#{name} does not exist; give the file that name first, then change this line"
    end

    # Each import with its line number. MemoryImports.prose drops the lines
    # in code blocks but keeps no line numbers, so it gets each line's number
    # in place of its text.
    def imports(file)
      lines = File.readlines(file)
      numbered = lines.each_with_index.map { |line, index| line.match?(MemoryImports::FENCE) ? line : "#{index + 1}\n" }
      MemoryImports.prose(numbered.join).map(&:to_i).flat_map do |number|
        MemoryImports.references(lines[number - 1]).map { |ref| [number, ref] }
      end
    end
  end
end
