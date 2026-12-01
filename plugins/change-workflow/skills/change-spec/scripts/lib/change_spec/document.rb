# frozen_string_literal: true

module ChangeSpec
  # Structure only. This class says where things are and never judges what they
  # say, because a check that has to re-find the table it is checking ends up with
  # its own slightly different idea of where that table started, and then two
  # checks disagree about the same document.
  #
  # Three parsing rules earned their place the hard way:
  #
  # 1. A heading or a table line inside a fenced code block is neither. The
  #    document shape reference is full of example headings inside fences, and a
  #    parser that counts those reports a two-section document as having ten.
  # 2. A table does not need outer pipes. `Id | Requirement` with `---|---` under
  #    it is valid GitHub markdown, and treating it as prose makes the checker
  #    report a requirement table that is on the screen as missing.
  # 3. Sentences span lines. Everything here is hard-wrapped at about 100
  #    columns, so measuring one physical line at a time means a 40-word sentence
  #    is measured as three short ones and no length rule can ever fire.
  class Document
    Section = Struct.new(:number, :title, :heading_line, :from, :to, keyword_init: true) do
      # Matched on the title alone: `## 12. Appendix — evidence` is as much an
      # appendix as `## Appendix`, and a reader who numbered it should not have
      # their evidence counted against the prose budget.
      def appendix?
        title.match?(/\Aappendix\b/i)
      end

      def covers?(line)
        line >= from && line <= to
      end
    end

    Heading = Struct.new(:level, :text, :line, keyword_init: true)
    Row = Struct.new(:line, :cells, keyword_init: true)
    Paragraph = Struct.new(:from, :to, :text, keyword_init: true)

    CodeBlock = Struct.new(:from, :to, :body, keyword_init: true) do
      # The fences are not content, so a 25-line cap means 25 lines between them.
      def size
        body.size
      end
    end

    Table = Struct.new(:from, :to, :headers, :rows, :caption, :caption_line, :preamble,
                       keyword_init: true) do
      # Named by what the column means, not by where it sits. Column positions
      # move between documents; the header text is what the shape promises.
      def column(pattern)
        headers.index { |h| h.match?(pattern) }
      end

      def cell(row, pattern)
        index = column(pattern)
        index && row.cells[index]
      end

      def first_column_values
        rows.map { |r| r.cells.first.to_s }
      end

      # A table can be labelled by a heading above it or by a bold line above it.
      # Nothing in the shape forbids the second, so both count as its label.
      def label
        [caption, preamble].compact.join(' ')
      end
    end

    FENCE = /\A\s*(?<marker>`{3,}|~{3,})/
    HEADING = /\A(?<hashes>\#{1,6})\s+(?<text>.+?)\s*\z/
    NUMBERED = /\A(?<number>\d+)\s*[.)]\s*(?<title>.*)\z/
    SEPARATOR = /\A\|?[\s:|-]*-[\s:|-]*\z/
    BULLET = /\A\s*(?:[-*+]|\d+[.)])\s+\S/
    QUOTE = /\A\s*>/
    LABEL_ONLY = /\A\s*\*\*[^*]+\*\*[[:punct:]]*\s*\z/

    attr_reader :path, :lines, :code_blocks, :headings, :sections, :tables

    def initialize(text, path: nil)
      @path = path
      @lines = text.split("\n", -1)
      @code_blocks = parse_code_blocks
      @in_code = build_code_index
      @headings = parse_headings
      @sections = parse_sections
      @tables = parse_tables
    end

    def self.read(path)
      new(File.read(path), path: path)
    end

    def title
      @lines.find { |l| l.start_with?('# ') }&.sub(/\A#\s+/, '')&.strip
    end

    # The title and the header block, which sit above the first `## ` heading and
    # are not prose.
    def header_text
      first = @sections.first
      @lines[0, first ? first.heading_line - 1 : @lines.size].join("\n")
    end

    def section(number)
      @sections.find { |s| s.number == number }
    end

    def appendix
      @sections.find(&:appendix?)
    end

    def in_code?(line)
      @in_code[line] == true
    end

    def heading_line?(line)
      @headings.any? { |h| h.line == line }
    end

    def table_line?(line)
      @tables.any? { |t| line >= t.from && line <= t.to }
    end

    # Used for section 1.1, which has its own word budget and its own no-code rule.
    def subsection(pattern, within: nil)
      start = @headings.find do |h|
        h.level >= 3 && h.text.match?(pattern) && (within.nil? || within.covers?(h.line))
      end
      return nil unless start

      following = @headings.find { |h| h.line > start.line && h.level <= start.level }
      stop = following ? following.line - 1 : (within ? within.to : @lines.size)
      Section.new(number: nil, title: start.text, heading_line: start.line, from: start.line, to: stop)
    end

    def headings_within(section, level: 3)
      @headings.select { |h| h.level == level && section.covers?(h.line) && h.line != section.heading_line }
    end

    def tables_within(section)
      @tables.select { |t| section.covers?(t.from) }
    end

    def code_blocks_within(section)
      @code_blocks.select { |b| section.covers?(b.from) }
    end

    def text_of(section)
      @lines[(section.from - 1)...section.to].to_a.join("\n")
    end

    def prose_lines(exclude_appendix: true)
      appendix_range = exclude_appendix && appendix ? (appendix.from..appendix.to) : nil
      start = @sections.first ? @sections.first.from : 1

      (start .. @lines.size).filter_map do |n|
        next if appendix_range&.cover?(n)
        next if in_code?(n) || heading_line?(n) || table_line?(n)

        text = @lines[n - 1].to_s
        next if text.strip.empty?

        [n, text]
      end
    end

    def prose_word_count
      count_words(prose_lines.map(&:last).join(' '))
    end

    # Wrapped lines joined back into one unit, so a sentence can be measured and a
    # bullet can be read whole. A new unit starts on a gap, a list item, a
    # blockquote, or a line that is only a bold label.
    def paragraphs(exclude_appendix: true)
      built = []
      prose_lines(exclude_appendix: exclude_appendix).each do |line, text|
        if built.empty? || line != built.last.to + 1 ||
           text.match?(BULLET) || text.match?(QUOTE) || text.match?(LABEL_ONLY)
          built << Paragraph.new(from: line, to: line, text: text.dup)
        else
          built.last.to = line
          built.last.text = "#{built.last.text} #{text.strip}"
        end
      end
      built
    end

    def bullets_within(section)
      paragraphs.select { |p| section.covers?(p.from) && p.text.match?(BULLET) }
    end

    # Rough by nature — splitting English on punctuation always is. It backs a
    # warning, so a fragment that is not really a sentence costs nothing.
    def sentences
      paragraphs.flat_map do |paragraph|
        strip_markup(paragraph.text).split(/(?<=[.!?])\s+/).filter_map do |raw|
          words = count_words(raw)
          [paragraph.from, raw.strip, words] if words >= 3
        end
      end
    end

    def count_words(text)
      strip_markup(text).scan(/[[:alnum:]][[:alnum:]'’-]*/).size
    end

    def strip_markup(text)
      text.dup
          .gsub(/\A\s*(?:[-*+]|\d+[.)])\s+/, '')
          .gsub(/\[([^\]]*)\]\([^)]*\)/, '\1')
          .gsub(/[*_~]+/, '')
          .gsub(/`([^`]*)`/, '\1')
          .gsub(/\A\s*>\s?/, '')
    end

    def cells(line)
      text = line.strip
      text = text[1..].to_s if text.start_with?('|')
      text = text[0..-2].to_s if text.end_with?('|')
      text.split('|', -1).map(&:strip)
    end

    private

    def parse_code_blocks
      blocks = []
      marker = nil
      opened_at = nil
      body = []

      @lines.each_with_index do |line, index|
        number = index + 1
        match = FENCE.match(line)

        if marker
          if match && match[:marker][0] == marker[0] && match[:marker].length >= marker.length
            blocks << CodeBlock.new(from: opened_at, to: number, body: body)
            marker = nil
            opened_at = nil
            body = []
          else
            body << line
          end
        elsif match
          marker = match[:marker]
          opened_at = number
        end
      end

      # An unclosed fence runs to the end of the file. Treating it as not-a-block
      # would count every heading below it, turning one typo into a page of
      # findings.
      blocks << CodeBlock.new(from: opened_at, to: @lines.size, body: body) if marker
      blocks
    end

    def build_code_index
      index = {}
      @code_blocks.each { |b| (b.from..b.to).each { |n| index[n] = true } }
      index
    end

    def parse_headings
      @lines.each_with_index.filter_map do |line, i|
        number = i + 1
        next if in_code?(number)

        match = HEADING.match(line)
        next unless match

        Heading.new(level: match[:hashes].length, text: match[:text], line: number)
      end
    end

    def parse_sections
      tops = @headings.select { |h| h.level == 2 }
      tops.each_with_index.map do |heading, i|
        stop = tops[i + 1] ? tops[i + 1].line - 1 : @lines.size
        numbered = NUMBERED.match(heading.text)
        Section.new(number: numbered && numbered[:number].to_i,
                    title: numbered ? numbered[:title].strip : heading.text,
                    heading_line: heading.line, from: heading.line, to: stop)
      end
    end

    def parse_tables
      tables = []
      n = 1
      while n <= @lines.size
        unless table_start?(n)
          n += 1
          next
        end

        last = n + 1
        last += 1 while last + 1 <= @lines.size && pipe_line?(last + 1)
        rows = ((n + 2)..last).map { |r| Row.new(line: r, cells: cells(@lines[r - 1])) }
        heading = preceding_heading(n)
        tables << Table.new(from: n, to: last, headers: cells(@lines[n - 1]), rows: rows,
                            caption: heading&.text, caption_line: heading&.line,
                            preamble: preamble_above(n, heading))
        n = last + 1
      end
      tables
    end

    def table_start?(line)
      pipe_line?(line) && line + 1 <= @lines.size && separator?(line + 1)
    end

    def pipe_line?(line)
      !in_code?(line) && @lines[line - 1].to_s.include?('|')
    end

    # The separator has to carry a pipe as well as dashes, or a plain `---` rule
    # under any sentence that happens to contain a pipe starts a table.
    def separator?(line)
      return false if in_code?(line)

      text = @lines[line - 1].to_s.strip
      text.include?('|') && text.match?(SEPARATOR)
    end

    def preceding_heading(line)
      @headings.select { |h| h.line < line }.max_by(&:line)
    end

    # The lines immediately above a table that label it. Two at most, because a
    # caption often sits between the label and the table ("18 combinations, 5 rows
    # after collapsing").
    #
    # It stops at the first bold-only line, and that is the whole point. Without
    # that stop, a subsection labelled `**4.2 Changed**` with a sentence above it
    # ("Nothing new is created.") produced a label that matched both the created
    # and the changed pattern, and the changed table was then checked as the list
    # of new objects.
    def preamble_above(line, heading)
      collected = []
      index = line - 1
      while index >= 1 && collected.size < 2
        break if heading && index <= heading.line
        break if in_code?(index)

        text = @lines[index - 1].to_s
        break if text.include?('|')

        unless text.strip.empty?
          collected.unshift(text.strip)
          break if text.match?(LABEL_ONLY)
        end
        index -= 1
      end
      collected.empty? ? nil : collected.join(' ')
    end
  end
end
