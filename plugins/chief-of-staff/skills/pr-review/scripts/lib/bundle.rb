# frozen_string_literal: true

require "fileutils"
require "json"

module MyRubyCodingAgents
  module Review
    # The review folder `review prepare` writes. Every input of the checks is
    # in it, and each check run writes its result into results/:
    #
    #   bundle.json      base, head, size, changed files, safety path hits,
    #                    guidance files, and the config used
    #   description.md   the title and the description
    #   diff.patch       the diff from base to head
    #   guidance/        the guidance files, as of the base commit
    #   results/         <check>.<run>.json, one per check run
    #   verdict.json, verdict.md   written by `review verdict`
    class Bundle
      FILE = "bundle.json"
      DESCRIPTION = "description.md"
      DIFF = "diff.patch"
      OUTPUTS = ["results", "verdict.json", "verdict.md"].freeze

      attr_reader :dir, :data

      # Raises Error when dir holds no bundle.
      def self.open(dir)
        path = File.join(dir, FILE)
        raise Error, "#{dir} is not a review bundle (no #{FILE}); run `review prepare` first" unless File.file?(path)

        new(dir, JSON.parse(File.read(path)))
      end

      # Writes a new bundle into dir. A folder that holds something other than
      # a bundle is refused; an earlier bundle there loses its results.
      def self.write(dir, data:, files:)
        refuse_other_content(dir)
        OUTPUTS.each { |name| FileUtils.rm_rf(File.join(dir, name)) }
        FileUtils.mkdir_p(File.join(dir, "results"))
        files.merge(FILE => "#{JSON.pretty_generate(data)}\n").each { |name, text| write_file(dir, name, text) }
        new(dir, data)
      end

      def self.write_file(dir, name, text)
        path = File.join(dir, name)
        FileUtils.mkdir_p(File.dirname(path))
        File.write(path, text)
      end
      private_class_method :write_file

      def self.refuse_other_content(dir)
        return unless Dir.exist?(dir) && !Dir.empty?(dir) && !File.file?(File.join(dir, FILE))

        raise Error, "#{dir} is not empty and is not a review bundle"
      end
      private_class_method :refuse_other_content

      def initialize(dir, data)
        @dir = dir
        @data = data
      end

      def root = data.fetch("root")
      def config = Config.new(**data.fetch("config").transform_keys(&:to_sym))
      def guidance = data.fetch("guidance")
      def size = data.fetch("size")
      def safety_hits = data.fetch("safety_hits")

      def result_path(check, run) = File.join(dir, "results", "#{check}.#{run}.json")

      # dir relative to the repository root when it is inside it.
      def shown_dir
        dir.start_with?("#{root}/") ? dir.delete_prefix("#{root}/") : dir
      end
    end
  end
end
