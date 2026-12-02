# frozen_string_literal: true

module CodebaseResearch
  # Resolves every `path:line` in a research document against the code, and prints
  # the line it actually landed on.
  #
  # This exists because a citation is the only thing that makes a research document
  # checkable, and a wrong one is worse than none: it reads as evidence. Subagent
  # output drifts in three specific ways — a line number one or two off after the
  # file moved, a filename with the directory dropped, and a path that never
  # existed. All three look completely plausible in prose. None of them survive
  # being resolved.
  class Citations
    Citation = Struct.new(:doc_line, :raw, :path, :start_line, :end_line, keyword_init: true)
    Result = Struct.new(:citation, :status, :detail, :text, keyword_init: true)

    # A path with an extension, then `:12`, `:12-40` or `#L12`. The leading guard
    # keeps it from biting into a longer token, and the extension must start with a
    # letter so `1.5:30` and a bare clock time are not paths.
    PATTERN = %r{
      (?<![\w/.:-])
      (?<path>/?(?:[A-Za-z0-9_.@+-]+/)*[A-Za-z0-9_@+-]+\.(?<ext>[A-Za-z][A-Za-z0-9]{0,7}))
      (?::(?<start>\d+)(?:[-–](?<end>\d+))?|\#L(?<hash>\d+))
    }x

    # A path with no directory and one of these endings is a hostname and a port,
    # not a file and a line.
    HOSTNAME_EXTS = %w[com net org io dev co uk ai sh app me gg tv].freeze

    # Every research document explains its own citation format, and the example it
    # uses is not a citation. Resolving it produces a broken-citation report on a
    # perfectly good document, every single run, which is how a check gets ignored.
    PLACEHOLDER = %r{\A(path/to/|path/)|\A(file|filename|foo|bar)\.[a-z]+\z}

    # Bullets under these headings are allowed to carry no citation: they are
    # questions, bookkeeping, or the citation list itself.
    UNCITED_OK_HEADINGS = [
      /open question/i, /coverage/i, /source/i, /decision/i, /question/i,
      /how to read/i, /out of scope/i, /further/i, /follow-?up/i, /contents/i
    ].freeze

    EVIDENCE_LABELS = /\b(UNVERIFIED|CLAIMED|ASSUMPTION|NOT FOUND|SKIPPED|NOT CHECKED|see below)\b/i

    # Booleans and nils appear on half the lines of a Ruby file, so finding one near a
    # citation says nothing. Everything else backticked is a usable signal.
    WEAK_TOKENS = %w[true false nil and or not if unless def end self].freeze

    Mismatch = Struct.new(:citation, :token, :found_at, keyword_init: true)

    def initialize(repo:, at: nil)
      @repo = File.expand_path(repo)
      @at = at.to_s.strip.empty? ? nil : at.to_s.strip
      @blobs = {}
    end

    # Citations that are examples of the format rather than claims about code.
    def placeholders(text)
      all_citations(text).select { |c| c.path.match?(PLACEHOLDER) }
    end

    def parse(text)
      all_citations(text).reject { |c| c.path.match?(PLACEHOLDER) }
    end

    private def all_citations(text)
      text.lines.each_with_index.flat_map do |line, index|
        found = []
        pos = 0
        while (m = PATTERN.match(line, pos))
          pos = m.end(0)
          before = line[0, m.begin(0)]
          next if before.match?(%r{://\S*\z})       # inside a URL
          next if before.match?(/\]\([^)]*\z/)      # inside a markdown link target
          next if !m[:path].include?('/') && HOSTNAME_EXTS.include?(m[:ext].downcase)

          found << Citation.new(doc_line: index + 1, raw: m[0], path: normalise(m[:path]),
                                start_line: (m[:start] || m[:hash]).to_i, end_line: m[:end]&.to_i)
        end
        found
      end
    end

    def resolve(citations)
      citations.map { |c| resolve_one(c) }
    end

    # Paths named without a line number. Weaker evidence — a reader cannot check
    # them against anything specific — so they are reported, not failed.
    def file_only_mentions(text)
      with_lines = all_citations(text).map(&:raw)
      text.lines.each_with_index.flat_map do |line, index|
        line.scan(%r{(?<![\w/.:-])((?:[A-Za-z0-9_.@+-]+/)+[A-Za-z0-9_@+-]+\.[A-Za-z][A-Za-z0-9]{0,7})})
            .flatten
            .reject { |path| with_lines.any? { |raw| raw.start_with?(path) } }
            .map { |path| normalise(path) }
            .reject { |path| path.match?(PLACEHOLDER) }
            .map { |path| [index + 1, path] }
      end.uniq
    end

    # Bullets that assert something and cite nothing. Fuzzy by nature, so the output
    # says "check these" rather than "these are wrong".
    #
    # A bullet is grouped with its continuation lines before being checked. Checking
    # line by line reports every bullet whose citation wrapped onto the next line,
    # which on a well-cited document is most of them.
    def uncited_bullets(text)
      logical_bullets(text).filter_map do |line_number, body, heading|
        next if heading && UNCITED_OK_HEADINGS.any? { |re| heading.match?(re) }
        next if body.length < 60
        next if body.match?(PATTERN) || body.match?(EVIDENCE_LABELS)

        [line_number, body.gsub(/\s+/, ' ').strip]
      end
    end

    # A citation to the top of a long file. It is a file mention with a line number
    # bolted on: line 1 of a Ruby file is a magic comment, and it supports no claim.
    #
    # This is also the one real defect the path heuristic in `token_mismatches` has to
    # hide, because Rails names `Subscription` after `subscription.rb` and flagging that overlap
    # would fire on almost every model citation in every document.
    def top_of_file_citations(results, min_length: 40)
      results.select { |r| r.status == :ok }.select do |r|
        next false unless r.citation.start_line <= 2 && r.citation.end_line.nil?

        (blob(r.citation.path)&.size || 0) > min_length
      end
    end

    # Citations that resolve to a real line, where the claim around them names
    # something the cited line does not contain.
    #
    # This is the defect that survives every other check: the line exists, so the
    # citation looks verified, and it is one or two lines off. Two independent review
    # passes found five of them in a document this script had just passed as clean —
    # the claim said `recurring_plans`, the cited line held the column name, and the
    # table name was the line above.
    #
    # A hit is not proof of a defect. It says "the words in the claim are not on the
    # line you sent the reader to", which is worth twenty seconds of looking.
    def token_mismatches(text, results, near: 3)
      resolved = results.select { |r| r.status == :ok }.map(&:citation)
      claim_blocks(text).flat_map do |from, to, body|
        in_block = resolved.select { |c| c.doc_line.between?(from, to) }
        next [] if in_block.empty?

        # A claim can carry two citations. Each backticked word is checked against the
        # citation nearest to it in the text, not against all of them, or a sentence
        # with two citations reports four findings and gets ignored.
        tokens_with_offsets(body).filter_map do |token, offset|
          citation = nearest_citation(in_block, body, offset)
          next unless citation
          next if token_belongs_to_path?(token, citation.path)

          lines = blob(citation.path)
          next unless lines
          next if line_holds?(lines, citation, token)

          Mismatch.new(citation: citation, token: token,
                       found_at: nearby_line(lines, citation.start_line, token, near))
        end.uniq { |m| [m.citation.doc_line, m.citation.raw, m.token] }
      end
    end

    private

    def tokens_with_offsets(body)
      offsets = []
      body.to_enum(:scan, /`([^`\n]+)`/).each { offsets << [Regexp.last_match(1), Regexp.last_match.begin(0)] }
      offsets.filter_map do |raw, offset|
        token = raw.strip.delete_suffix(':')
        next if token.match?(PATTERN) || token.length < 4
        next unless token.match?(/\A[A-Za-z_][A-Za-z0-9_:.#?!]*\z/)
        next if WEAK_TOKENS.include?(token.downcase)

        [token, offset]
      end
    end

    def nearest_citation(citations, body, offset)
      citations.min_by do |c|
        at = body.index(c.raw)
        at ? (at - offset).abs : Float::INFINITY
      end
    end

    # A word that is part of the file's own name is being used to name the file, not
    # to point at a line inside it.
    def token_belongs_to_path?(token, path)
      flat = path.downcase.gsub(/[^a-z0-9]/, '')
      flat.include?(token.downcase.gsub(/[^a-z0-9]/, ''))
    end

    # A fully qualified name in prose against a bare `def` in code is normal, so the
    # last segment counts as present too.
    def line_holds?(lines, citation, token)
      last = token.split(/[#.:]+/).last.to_s
      candidates = [token, (last if last.length >= 4)].compact
      (citation.start_line..(citation.end_line || citation.start_line)).any? do |n|
        candidates.any? { |t| lines[n - 1].to_s.include?(t) }
      end
    end

    def nearby_line(lines, from, token, near)
      ((from - near)..(from + near)).find do |n|
        n >= 1 && n <= lines.size && lines[n - 1].to_s.include?(token)
      end
    end

    # One claim is one bullet with its wrapped lines, or one paragraph. Grouping only
    # on blank lines merges a whole numbered list into a single claim, and then every
    # word in the list is checked against every citation in it.
    def claim_blocks(text)
      blocks = []
      current = nil
      text.lines.each_with_index do |line, index|
        if line.strip.empty? || line.start_with?('#') || line.start_with?('|')
          current = nil
        elsif line.match?(BULLET_START) || current.nil?
          current = [index + 1, index + 1, line.dup]
          blocks << current
        else
          current[1] = index + 1
          current[2] << line
        end
      end
      blocks
    end

    BULLET_START = /\A\s*(?:[-*+]|\d+\.)\s+\S/

    # [first line number, the whole bullet including its wrapped lines, the heading
    # it sits under]
    def logical_bullets(text)
      bullets = []
      heading = nil
      current = nil
      text.lines.each_with_index do |line, index|
        if line.start_with?('#')
          heading = line
          current = nil
        elsif line.match?(BULLET_START)
          current = [index + 1, line.dup, heading]
          bullets << current
        elsif current && line.match?(/\A\s+\S/)
          current[1] << line
        else
          current = nil
        end
      end
      bullets
    end

    private

    def normalise(path)
      path.delete_prefix("#{@repo}/").delete_prefix('./')
    end

    def resolve_one(citation)
      lines = blob(citation.path)
      return suggest(citation) if lines.nil?
      return Result.new(citation: citation, status: :empty_file, detail: 'file is empty') if lines.empty?

      last = citation.end_line || citation.start_line
      if citation.start_line < 1 || last > lines.size
        return Result.new(citation: citation, status: :line_out_of_range,
                          detail: "file has #{lines.size} lines")
      end

      Result.new(citation: citation, status: :ok, detail: nil,
                 text: lines[citation.start_line - 1].to_s.strip[0, 120])
    end

    # A citation that dropped the directory is the most common failure, and it is
    # recoverable when exactly one file in the repo has that basename.
    def suggest(citation)
      matches = by_basename[File.basename(citation.path)] || []
      if matches.size == 1
        Result.new(citation: citation, status: :wrong_path, detail: "did you mean #{matches.first}?")
      elsif matches.size.between?(2, 6)
        Result.new(citation: citation, status: :wrong_path,
                   detail: "#{matches.size} files share that name: #{matches.join(', ')}")
      else
        Result.new(citation: citation, status: :missing_file,
                   detail: @at ? "not in #{@at[0, 12]}" : 'no such file')
      end
    end

    def blob(path)
      return @blobs[path] if @blobs.key?(path)

      @blobs[path] = read_blob(path)
    end

    def read_blob(path)
      if @at
        out = IO.popen(['git', '-C', @repo, 'show', "#{@at}:#{path}"], err: File::NULL, &:read)
        $?&.success? ? out.lines : nil
      else
        full = File.join(@repo, path)
        File.file?(full) ? File.readlines(full) : nil
      end
    rescue StandardError
      nil
    end

    def by_basename
      @by_basename ||= begin
        args = @at ? ['ls-tree', '-r', '--name-only', @at] : ['ls-files']
        IO.popen(['git', '-C', @repo, *args], err: File::NULL, &:read)
          .lines.map(&:chomp)
          .group_by { |p| File.basename(p) }
      rescue StandardError
        {}
      end
    end
  end
end
