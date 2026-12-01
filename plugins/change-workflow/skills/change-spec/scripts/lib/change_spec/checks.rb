# frozen_string_literal: true

require_relative 'document'

module ChangeSpec
  # The mechanical half of the self-check. Everything here can be decided by
  # reading the document; nothing here needs judgement.
  #
  # The split matters. A checklist a person runs by hand gets skipped on the day it
  # would have caught something, and the first parts to be skipped are the boring
  # cross-references: is every requirement tested, does every OPEN id have an
  # owner, does every new object have an interface. A script never gets bored of
  # those. What stays in references/self-check.md is what a script cannot do —
  # would a wrong implementation fail this test, is this the smallest change,
  # would a manager understand the summary.
  #
  # A finding is an error when the document is incomplete or contradicts itself,
  # and a warning when it is a place worth looking. Warnings never fail the run,
  # because a check that reports things which are not problems gets switched off,
  # and the real errors are switched off with it.
  class Checks
    Finding = Struct.new(:severity, :code, :line, :message, keyword_init: true)
    CallNode = Struct.new(:line, :name, :marker, :text, keyword_init: true)
    Scenario = Struct.new(:line, :id, :text, keyword_init: true)

    REQUIRED_SECTIONS = [
      [1, /summar/i, 'Summary and scope'],
      [2, /requirement/i, 'Requirements'],
      [3, /exists today/i, 'What exists today'],
      [4, /object/i, 'Objects'],
      [5, /interface/i, 'Interfaces'],
      [6, /decision/i, 'Decisions'],
      [7, /logic/i, 'Main logic and call flow'],
      [8, /test case/i, 'Test cases'],
      [9, /verif/i, 'Build order and verification'],
      [10, /open question/i, 'Risks, corrections and open questions'],
      [11, /rollout/i, 'Rollout and undo']
    ].freeze

    HEADER_LABELS = ['Repo:', 'Date:', 'Reviewed by:', 'Prose words:', 'Requirements:'].freeze

    # A cell holding one of these is a cell nobody filled in. A dash reads as "not
    # applicable" to the person who wrote it and as "unfinished" to everyone else,
    # which is why the shape asks for the reason in the cell.
    #
    # `unknown` is deliberately not here: it is a real value of a three-valued
    # condition, and rejecting it would tell an author their filled cell is empty.
    BLANK_CELL = %r{\A(|[-–—_.]+|\?+|tbd|todo|n/?a)\z}i

    # The vague forms only. "add validation that the period start is the first of the month" is a
    # specified piece of work and the earlier version of this list failed it.
    PLACEHOLDERS = [
      [/\bTBD\b/i, 'TBD'],
      [/\bTODO\b/i, 'TODO'],
      [/\bXXX\b/, 'XXX'],
      [/\?\?\?/, '???'],
      [/to be (decided|determined|confirmed)/i, 'to be decided'],
      [/handle (the )?edge ?cases?/i, 'handle edge cases'],
      [/\badd (appropriate |proper |some )?error handling\b(?!\s+(for|to|around|in|of|on|when|that|so))/i,
       'add error handling'],
      [/\badd (appropriate |proper |some )?validation\b(?!\s+(that|of|for|on|when|to))/i, 'add validation'],
      [/\badd (appropriate |proper |some )?logging\b(?!\s+(that|of|for|on|when|to))/i, 'add logging'],
      [/as appropriate/i, 'as appropriate'],
      [/and so on\b/i, 'and so on'],
      [/\betc\b\.?/i, 'etc'],
      [/implement later/i, 'implement later'],
      [/fill in( the)? (details|rest)/i, 'fill in the details'],
      [/should probably/i, 'should probably'],
      [/might want to/i, 'might want to']
    ].freeze

    # Each pattern needs the pointer as well as the verb. Without it,
    # "as described by the finance lead" — which the shape asks for in section 2 —
    # was reported as a cross-reference.
    SELF_REFERENCES = [
      [/\bas (described|shown|noted|listed|set out)\s+(above|below|earlier|in (section|table|row)\s*\d)/i,
       'as described above'],
      [/\bas above\b/i, 'as above'],
      [/\bas in (section|table|row)\s*\d/i, 'as in section N'],
      [/\bsame as (the )?(row|table|section|case|piece|one)\s*(above|below|before|previous)/i,
       'same as the row above'],
      [/\bsee (the )?(section|table|row|case)\s*\d/i, 'see section N'],
      [/\bprevious row\b/i, 'previous row'],
      [/\bthe (table|row|section) above\b/i, 'the table above'],
      [/\bditto\b/i, 'ditto']
    ].freeze

    # The error-level half of the word list in
    # references/simple-technical-english.md. Errors rather than warnings because
    # each one hides which thing does what, which is the failure this document
    # exists to prevent. Only the verb forms: "a unique key on the account column"
    # is a plain database fact, not the jargon "keyed off".
    BANNED_WORDS = [
      [/\bkeyed (off|on)\b/i, 'keyed off'],
      [/\bkey off\b/i, 'key off'],
      [/\bre-?key(ed|ing)?\b/i, 're-key'],
      [/\bcarve[ -]?outs?\b/i, 'carve-out'],
      [/\bre-?stamp/i, 're-stamp'],
      [/\bgrain\b/i, 'grain'],
      [/\bsource of truth\b/i, 'source of truth']
    ].freeze

    JARGON_WORDS = [
      [/\bleverag(e|ing|ed)\b/i, 'leverage'],
      [/\bsunset(ting|ted)?\b/i, 'sunset'],
      [/\bmoving parts\b/i, 'moving parts'],
      [/\blow[- ]hanging fruit\b/i, 'low-hanging fruit'],
      [/at the end of the day/i, 'at the end of the day'],
      [/\bholistic/i, 'holistic'],
      [/\bseamless/i, 'seamless'],
      [/\brobust\b/i, 'robust'],
      [/\bideat(e|ing|ion)\b/i, 'ideate'],
      [/\borchestrat(e|es|ing|ion)\b/i, 'orchestrate'],
      [/\belegant\b/i, 'elegant'],
      [/\bnon-?trivial\b/i, 'non-trivial'],
      [/\bsimply\b/i, 'simply'],
      [/\bobviously\b/i, 'obviously']
    ].freeze

    CODE_IN_PROSE = [
      [/`/, 'a backtick'],
      [/[A-Za-z_]::[A-Za-z_]/, 'a Ruby namespace'],
      [/(?<![\w#])#[a-z_][a-z_0-9]*[?!]?/, 'a method name'],
      [%r{\b[\w./-]*\.(rb|rake|erb|yml|yaml|json|sql|js|ts|jsx|tsx|rbi|md)\b}, 'a file path']
    ].freeze

    SUMMARY_QUESTIONS = [
      [/what is the problem/i, 'What is the problem?'],
      [/what are we going to do/i, 'What are we going to do about it?'],
      [/who will notice/i, 'Who will notice the difference, and what will they see?'],
      [/what is the risk/i, 'What is the risk if we get it wrong?'],
      [/how big is it/i, 'How big is it?']
    ].freeze

    CREATED_TABLE = /\b4\.1\b|\bcreated\b|\bnew objects?\b/i
    CHANGED_TABLE = /\b4\.2\b|\bchanged\b|\bmodified\b/i
    DELETED_TABLE = /\b4\.3\b|\bdeleted\b|\bremoved\b/i
    CONTRACT_COLUMN = /interface change|contract change|contract\?|interface\?/i
    STRENGTH_COLUMN = /wrong implementation/i

    # `unknown` is a legal cell value in general, because unknown is a real state of
    # some things. It is not a legal answer to "does the contract change?" or to
    # "would a wrong implementation fail it?", and those two columns are the whole
    # reason this exists.
    ANSWERED = /\A(yes|no)\b|\AOPEN-\d+/i

    CITATION = %r{[\w/.-]+\.[a-z]{1,6}:\d+}
    EVIDENCE_LABEL = /\b(UNVERIFIED|ASSUMPTION|NOT FOUND|OPEN-\d+)\b/

    # Declared rather than discovered, and enforced at the point a finding is
    # created. The reader meets a finding as `L112 empty-cell ...` and looks the
    # code up in references/self-check.md, so a code that exists in the script and
    # not in the reference is a code they cannot look up. A test compares these two
    # lists against that file in both directions; the guard in `error` and
    # `warning` below is what stops a new code being added without it.
    ERROR_CODES = %w[
      missing-title header-missing reviewed-by-blank missing-section section-order
      prose-over-budget summary-missing summary-over-budget code-in-summary
      empty-cell open-unanswered requirements-table-missing requirement-duplicate
      requirement-not-mapped requirement-not-tested requirement-unknown
      object-no-interface contract-column-missing contract-not-detailed
      table-too-long unknown-table-reference unknown-case-reference
      interface-too-long pseudocode-too-many pseudocode-too-long
      call-tree-missing call-tree-too-long call-tree-unmarked call-tree-marking
      object-not-in-call-tree
      scenarios-missing scenarios-too-many scenario-untraced scenario-no-diagram
      scenario-diagram-too-long
      case-table-missing weak-case case-strength-not-answered contract-not-answered
      pieces-missing piece-no-verify
      placeholder self-reference banned-word
    ].freeze

    WARNING_CODES = %w[
      section-title missing-appendix summary-question open-unused open-no-owner
      open-no-assumption open-no-cost no-decision-table table-not-covered
      table-empty table-row-columns objects-tables-unlabelled
      scenario-diagram-not-mermaid table-not-in-scenario
      exists-today-too-long uncited-fact no-citations long-sentence jargon
    ].freeze

    # Section 7 holds three different kinds of fenced block, and every check there
    # has to know which one it is looking at. The headings are how they are told
    # apart, so renaming one in the document shape without renaming it here is how
    # the pseudocode cap starts counting the call tree.
    CALL_TREE_SUBSECTION = /call tree/i
    SCENARIO_SUBSECTION = /scenario trace/i
    PSEUDOCODE_SUBSECTION = /pseudocode/i

    # Only the leading indentation and box-drawing characters are stripped.
    # Everything after them is the call.
    TREE_GLYPHS = /\A[\s─-╿|+\-]+/

    # `unchanged` is not padding. An unmarked node is a node nobody decided about,
    # and which of these objects the change touches is the whole reason the tree is
    # in the document. `unchanged` comes first in the alternation so that it is not
    # read as the word `changed` with a prefix in front of it.
    CALL_TREE_MARKER = /\b(unchanged|changed|new)\s*\z/i

    # `**S1 - the billing period is already billed** (T1 row 2, proved by C3)`, and the same
    # line written as a bullet or as a heading.
    SCENARIO_LABEL = /\A\s*(?:[-*+]\s+)?(?:\#+\s+)?\*{0,2}\s*(S\d+)\b/

    LONG_SENTENCE_WORDS = 25
    MAX_EXISTING_FACTS = 5
    MAX_INTERFACE_LINES = 15
    MAX_PSEUDOCODE_BLOCKS = 3
    MAX_PSEUDOCODE_LINES = 25
    MAX_TABLE_ROWS = 12
    MAX_CALL_TREE_LINES = 30
    MAX_SCENARIOS = 8
    MAX_SCENARIO_DIAGRAM_LINES = 20

    attr_reader :doc, :findings, :stats

    def initialize(doc, prose_budget: 1200, summary_budget: 200)
      @doc = doc
      @prose_budget = prose_budget
      @summary_budget = summary_budget
      @findings = []
      @stats = {}
      @decision_table_ids = []
      @case_ids = []
      @created_objects = nil
      @changed_objects = nil
    end

    def run
      check_sections
      check_header
      check_prose_budget
      check_summary
      check_what_exists_today
      check_tables
      check_open_ids
      check_objects
      check_decision_tables
      check_test_cases
      check_requirements
      check_call_flow
      check_pseudocode
      check_pieces
      check_language
      @findings.sort_by! { |f| [f.line, f.code] }
      self
    end

    def errors
      @findings.select { |f| f.severity == :error }
    end

    def warnings
      @findings.select { |f| f.severity == :warning }
    end

    private

    def error(code, line, message)
      raise ArgumentError, "undeclared error code #{code.inspect}" unless ERROR_CODES.include?(code)

      @findings << Finding.new(severity: :error, code: code, line: line, message: message)
    end

    def warning(code, line, message)
      raise ArgumentError, "undeclared warning code #{code.inspect}" unless WARNING_CODES.include?(code)

      @findings << Finding.new(severity: :warning, code: code, line: line, message: message)
    end

    # --- shape and header -------------------------------------------------

    def check_sections
      REQUIRED_SECTIONS.each do |number, pattern, name|
        section = doc.section(number)
        if section.nil?
          error('missing-section', 1, "section #{number} (#{name}) is not in the document")
        elsif !section.title.match?(pattern)
          warning('section-title', section.heading_line,
                  "section #{number} is titled #{section.title.inspect}; expected it to mention #{name}")
        end
      end

      warning('missing-appendix', 1, 'there is no appendix section for the evidence') unless doc.appendix

      numbers = doc.sections.map(&:number).compact
      return if numbers == numbers.sort

      error('section-order', 1, "the section numbers do not run upwards: #{numbers.join(', ')}")
    end

    def check_header
      error('missing-title', 1, 'the document has no `# ` title line') if doc.title.to_s.empty?

      header = doc.header_text
      HEADER_LABELS.each do |label|
        next if header.include?(label)

        error('header-missing', 1, "the header block has no #{label.chomp(':')} line")
      end

      # Spaces and tabs only. `\s` would swallow the newline and read the next
      # header line as the value, so a blank Reviewed by would pass.
      match = header.match(/\*\*Reviewed by:\*\*[ \t]*(?<value>.*)/)
      return unless match && match[:value].strip.empty?

      error('reviewed-by-blank', 1,
            'Reviewed by is blank. Write "self-check", or "self-check + <tool>" naming which tool gave the second opinion')
    end

    def check_prose_budget
      words = doc.prose_word_count
      @stats[:prose_words] = words
      return if words <= @prose_budget

      error('prose-over-budget', 1,
            "the prose is #{words} words, over the #{@prose_budget} budget. " \
            'Something is explained twice, evidence is in the body, or the change wants splitting')
    end

    # --- section 1.1 ------------------------------------------------------

    def check_summary
      section = doc.section(1)
      return unless section

      summary = doc.subsection(/1\.1|plain words/i, within: section)
      unless summary
        error('summary-missing', section.heading_line,
              'section 1 has no "1.1 In plain words" block — the part a developer repeats to their manager')
        return
      end

      words = doc.count_words(summary_prose(summary).map(&:last).join(' '))
      @stats[:summary_words] = words
      if words > @summary_budget
        error('summary-over-budget', summary.heading_line,
              "the plain-words summary is #{words} words, over the #{@summary_budget} budget")
      end

      check_summary_has_no_code(summary)

      text = doc.text_of(summary)
      SUMMARY_QUESTIONS.each do |pattern, question|
        next if text.match?(pattern)

        warning('summary-question', summary.heading_line,
                "the plain-words summary does not answer: #{question}")
      end
    end

    def summary_prose(summary)
      doc.prose_lines(exclude_appendix: false).select { |line, _| summary.covers?(line) }
    end

    def check_summary_has_no_code(summary)
      doc.code_blocks_within(summary).each do |block|
        error('code-in-summary', block.from,
              'the plain-words summary contains a code block. It has to work as plain sentences')
      end

      summary_prose(summary).each do |line, text|
        CODE_IN_PROSE.each do |pattern, what|
          next unless text.match?(pattern)

          error('code-in-summary', line,
                "the plain-words summary contains #{what}: #{text.strip[0, 70].inspect}. " \
                'Say it without naming code, or it cannot be pasted into a message')
          break
        end
      end
    end

    # --- section 3 --------------------------------------------------------

    def check_what_exists_today
      section = doc.section(3)
      return unless section

      facts = doc.bullets_within(section)
      if facts.size > MAX_EXISTING_FACTS
        warning('exists-today-too-long', section.heading_line,
                "section 3 states #{facts.size} facts, over #{MAX_EXISTING_FACTS}. " \
                'The change probably spans two areas')
      end

      facts.each do |fact|
        next if fact.text.match?(CITATION) || fact.text.match?(EVIDENCE_LABEL)

        warning('uncited-fact', fact.from,
                'this states current behaviour with no path:line and no UNVERIFIED or ASSUMPTION label: ' \
                "#{doc.strip_markup(fact.text).strip[0, 60].inspect}")
      end
    end

    # --- tables -----------------------------------------------------------

    def check_tables
      body_tables.each do |table|
        if table.rows.empty?
          warning('table-empty', table.from,
                  'this table has a header and no rows. Write the sentence instead — ' \
                  'an empty table reads as unfinished')
          next
        end

        table.rows.each { |row| check_row(table, row) }
      end
    end

    # A row shorter than its header is the same defect as a blank cell, and it used
    # to pass with only a warning about the count — so deleting the cell was a way
    # round every "this column is never blank" rule in the shape.
    def check_row(table, row)
      table.headers.each_with_index do |header, index|
        cell = row.cells[index]
        next if cell && !cell.match?(BLANK_CELL)

        name = header.to_s.empty? ? "column #{index + 1}" : header
        missing = cell.nil? ? 'has no cell at all' : 'is empty'
        error('empty-cell', row.line,
              "#{name.inspect} #{missing}. Write a value, `any`, " \
              '`not applicable because ...`, or an `OPEN-n` id')
      end

      return unless row.cells.size > table.headers.size

      warning('table-row-columns', row.line,
              "this row has #{row.cells.size} cells; the header has #{table.headers.size}")
    end

    def body_tables
      appendix = doc.appendix
      doc.tables.reject { |t| appendix&.covers?(t.from) }
    end

    # --- OPEN ids ---------------------------------------------------------

    def check_open_ids
      section = doc.section(10)
      used = {}
      answered = {}

      doc.lines.each_with_index do |text, i|
        line = i + 1
        text.scan(/OPEN-(\d+)/).flatten.each do |id|
          if section&.covers?(line)
            answered[id] ||= line
          else
            used[id] ||= line
          end
        end
      end

      @stats[:open_ids] = (used.keys | answered.keys).size

      (used.keys - answered.keys).each do |id|
        error('open-unanswered', used[id],
              "OPEN-#{id} is used here but has no entry in section 10. It needs the question, " \
              'the owner, what we assume meanwhile, and the cost if that is wrong')
      end

      (answered.keys - used.keys).each do |id|
        warning('open-unused', answered[id],
                "OPEN-#{id} is listed in section 10 but nothing in the document depends on it")
      end

      answered.each { |id, line| check_open_entry(id, line) }
    end

    def check_open_entry(id, line)
      text = entry_text(line)
      {
        'open-no-owner' => [/owner/i, 'names no owner, so nobody is chasing the answer'],
        'open-no-assumption' => [/assum/i, 'does not say what we assume meanwhile, so work cannot continue'],
        'open-no-cost' => [/cost|if (that is |it is )?wrong|if the assumption/i,
                           'does not say what it costs if the assumption is wrong, so nobody knows whether to chase it']
      }.each do |code, (pattern, complaint)|
        next if text.match?(pattern)

        warning(code, line, "the OPEN-#{id} entry #{complaint}")
      end
    end

    # One entry with the lines that wrap under it, including its indented
    # sub-bullets — an owner written on a sub-bullet is still an owner.
    def entry_text(line)
      collected = [doc.lines[line - 1].to_s]
      index = line
      while index < doc.lines.size
        text = doc.lines[index].to_s
        break if text.strip.empty? || text.start_with?('#')
        break if text.match?(/\A[-*+]\s+\S/)

        collected << text
        index += 1
      end
      collected.join(' ')
    end

    # --- objects and interfaces ------------------------------------------

    def check_objects
      section = doc.section(4)
      interfaces = doc.section(5)
      return unless section

      tables = doc.tables_within(section)
      created = pick_table(tables, CREATED_TABLE)
      changed = pick_table(tables, CHANGED_TABLE)

      if tables.any? && created.nil? && changed.nil?
        warning('objects-tables-unlabelled', section.heading_line,
                'no table in section 4 sits under a heading naming 4.1 Created or 4.2 Changed, ' \
                'so neither the interface check nor the contract check can run')
      end

      check_created_objects(created, interfaces)
      check_changed_objects(changed, interfaces)
    end

    # Anchored on the subsection the table sits under, with no fallback to
    # position. The shape tells authors to keep an empty subsection's heading and
    # write a sentence, so a change that creates nothing has 4.1 with no table —
    # and a positional fallback then treated the 4.2 Changed table as the list of
    # new objects and demanded an interface for every existing object in it.
    # A label that matches two of the three subsections names neither of them
    # unambiguously, so it is skipped rather than guessed at.
    def pick_table(tables, pattern)
      others = [CREATED_TABLE, CHANGED_TABLE, DELETED_TABLE] - [pattern]
      tables.find do |t|
        t.label.match?(pattern) && others.none? { |other| t.label.match?(other) }
      end
    end

    def check_created_objects(table, interfaces)
      return unless table

      names = object_names(table)
      @created_objects = names
      @stats[:objects_created] = names.size
      return unless interfaces

      listed = interface_listings(interfaces)
      names.each do |name, line|
        next if listed.include?(name)

        error('object-no-interface', line,
              "#{name} is created in section 4 but has no interface listing in section 5. " \
              'Write its initializer arguments, its public methods and what they return, and its readers')
      end
    end

    # Only the headings and the listing blocks of section 5 count. Searching the
    # whole section would accept an object named once in the 5.2 contract table,
    # which is not an interface listing.
    def interface_listings(interfaces)
      headings = (3..6).flat_map { |level| doc.headings_within(interfaces, level: level) }.map(&:text)
      blocks = doc.code_blocks_within(interfaces).flat_map(&:body)
      (headings + blocks).join("\n")
    end

    def check_changed_objects(table, interfaces)
      return unless table

      names = object_names(table)
      @changed_objects = names
      @stats[:objects_changed] = names.size

      index = table.column(CONTRACT_COLUMN)
      unless index
        error('contract-column-missing', table.from,
              'section 4.2 has no "Public interface change?" column. ' \
              'Every changed object needs an explicit yes or no')
        return
      end

      table.rows.each do |row|
        answer = row.cells[index].to_s
        next if answer.match?(ANSWERED)

        error('contract-not-answered', row.line,
              "the interface-change answer for #{clean_name(row.cells.first)} is #{answer.inspect}. " \
              'It has to start with yes or no, or be an OPEN-n id with an entry in section 10')
      end

      return unless interfaces

      text = doc.text_of(interfaces)
      table.rows.each do |row|
        next unless row.cells[index].to_s.match?(/\Ayes\b/i)

        name = clean_name(row.cells.first)
        next if name.empty? || text.include?(name)

        error('contract-not-detailed', row.line,
              "#{name} is marked as an interface change but section 5.2 has no row for it. Say what it " \
              'was, what it becomes, whether it is backwards compatible, and what changes with it')
      end
    end

    def object_names(table)
      table.rows.filter_map do |row|
        name = clean_name(row.cells.first)
        [name, row.line] unless name.empty?
      end
    end

    def clean_name(value)
      value.to_s.delete('`*').strip
    end

    # --- decisions --------------------------------------------------------

    def check_decision_tables
      section = doc.section(6)
      return unless section

      tables = doc.tables_within(section).select { |t| t.label.match?(/\bT\d+\b/) }
      @stats[:decision_tables] = tables.size

      if tables.empty?
        warning('no-decision-table', section.heading_line,
                'no table in section 6 carries a T id in its heading or its label. ' \
                'Any rule with more than one condition needs one')
      end

      tables.each do |table|
        next unless table.rows.size > MAX_TABLE_ROWS

        error('table-too-long', table.from,
              "#{table.caption.to_s[0, 40]} has #{table.rows.size} rows, over #{MAX_TABLE_ROWS}. " \
              'Two rules are tangled together — split the table')
      end

      @decision_table_ids = tables.flat_map { |t| t.label.scan(/\bT\d+\b/) }.uniq
      check_decision_table_coverage(section)
    end

    def check_decision_table_coverage(_section)
      tests = doc.section(8)
      return unless tests

      text = doc.text_of(tests)
      @decision_table_ids.each do |id|
        next if text.match?(/\b#{Regexp.escape(id)}\b/)

        warning('table-not-covered', tests.heading_line,
                "#{id} is never mentioned in section 8, so no test case is tied to its rows")
      end
    end

    # --- test cases -------------------------------------------------------

    def check_test_cases
      section = doc.section(8)
      return unless section

      table = doc.tables_within(section).find { |t| t.column(STRENGTH_COLUMN) }
      unless table
        error('case-table-missing', section.heading_line,
              'section 8 has no case table with a "Would a wrong implementation fail it?" column')
        return
      end

      @case_table = table
      @case_ids = table.first_column_values.filter_map { |v| clean_name(v)[/\AC\d+\z/] }
      @stats[:test_cases] = table.rows.size

      index = table.column(STRENGTH_COLUMN)
      table.rows.each do |row|
        answer = row.cells[index].to_s
        next if answer.match?(ANSWERED)

        error('case-strength-not-answered', row.line,
              "#{clean_name(row.cells.first)} answers #{answer.inspect} to the question whether a " \
              'wrong implementation would fail it. It has to start with yes or no')
      end

      table.rows.each do |row|
        next unless row.cells[index].to_s.match?(/\Ano\b/i)

        error('weak-case', row.line,
              "#{clean_name(row.cells.first)} says a wrong implementation would also pass it. " \
              'Delete the case — a test that cannot fail costs maintenance and proves nothing')
      end

      report_unknown_ids(/\bC\d+\b/, @case_ids, 'unknown-case-reference',
                        'is referenced here but section 8 has no case with that id', [6, 7, 8])
    end

    # --- requirements -----------------------------------------------------

    def check_requirements
      section = doc.section(2)
      return unless section

      table = doc.tables_within(section).find do |t|
        t.first_column_values.any? { |v| clean_name(v).match?(/\AR\d+\z/) }
      end

      unless table
        error('requirements-table-missing', section.heading_line,
              'section 2 has no requirement table with R1, R2, ... in the first column')
        return
      end

      ids = table.rows.filter_map { |row| clean_name(row.cells.first)[/\AR\d+\z/] }
      @stats[:requirements] = ids.size

      ids.tally.select { |_, count| count > 1 }.each_key do |id|
        error('requirement-duplicate', table.from, "#{id} is used for more than one requirement")
      end

      mapped = mapped_requirements
      tested = tested_requirements

      ids.uniq.each do |id|
        unless mapped.include?(id)
          error('requirement-not-mapped', table.from,
                "#{id} is served by no decision and no decision-table row in section 6")
        end
        next if tested.include?(id)

        error('requirement-not-tested', table.from,
              "#{id} appears in no case in the section 8 table's requirement column")
      end

      report_unknown_ids(/\bR\d+\b/, ids.uniq, 'requirement-unknown',
                         'is referenced here but is not defined in section 2', [6, 8])
    end

    # Only the traceability table and the "serves" lines count. A plain text search
    # over the whole section accepted a sentence in "deliberately not tested" as
    # proof that the requirement was covered.
    def mapped_requirements
      section = doc.section(6)
      return [] unless section

      from_tables = doc.tables_within(section).flat_map do |table|
        next [] unless table.column(/requirement/i)

        table.rows.flat_map { |row| table.cell(row, /requirement/i).to_s.scan(/\bR\d+\b/) }
      end

      from_serves = doc.lines[(section.from - 1)...section.to].to_a
                       .select { |line| line.match?(/\bserves\b/i) }
                       .flat_map { |line| line.scan(/\bR\d+\b/) }

      (from_tables + from_serves).uniq
    end

    def tested_requirements
      return [] unless @case_table

      index = @case_table.column(/requirement/i)
      return [] unless index

      @case_table.rows.flat_map { |row| row.cells[index].to_s.scan(/\bR\d+\b/) }.uniq
    end

    def report_unknown_ids(pattern, known, code, complaint, sections)
      sections.each do |number|
        section = doc.section(number)
        next unless section

        (section.from..section.to).each do |line|
          next if doc.in_code?(line)

          doc.lines[line - 1].to_s.scan(pattern).uniq.each do |id|
            next if known.include?(id)

            error(code, line, "#{id} #{complaint}")
          end
        end
      end
    end

    # --- the call tree and the scenario traces ----------------------------

    # Section 4 says which objects exist after the change. This says how they reach
    # each other, and what path each case takes. The two halves catch different
    # things: the tree catches an object nobody calls and a marking that disagrees
    # with section 4, and the traces catch a decision-table row whose path through
    # the code nobody worked out.
    def check_call_flow
      logic = doc.section(7)
      return unless logic

      check_call_tree(logic, doc.subsection(CALL_TREE_SUBSECTION, within: logic))
      check_scenarios(logic, doc.subsection(SCENARIO_SUBSECTION, within: logic))
    end

    def check_call_tree(logic, tree)
      unless tree
        error('call-tree-missing', logic.heading_line,
              'section 7 has no call tree subsection. Draw it: the entry point, then one line per ' \
              'call it makes, each line marked NEW, CHANGED or unchanged')
        return
      end

      blocks = doc.code_blocks_within(tree)
      if blocks.empty?
        error('call-tree-missing', tree.heading_line,
              'the call tree subsection has no fenced block in it. Draw the tree: the entry point, ' \
              'then one line per call it makes, each line marked NEW, CHANGED or unchanged')
        return
      end

      nodes = blocks.flat_map do |block|
        if block.size > MAX_CALL_TREE_LINES
          error('call-tree-too-long', block.from,
                "this call tree is #{block.size} lines, over #{MAX_CALL_TREE_LINES}. " \
                'Stop at the objects the change touches and the ones they call')
        end
        call_tree_nodes(block)
      end

      check_call_tree_markings(nodes)
      check_objects_reached(tree)
    end

    # A blank line groups the tree and a `# ` line comments it. Everything else in
    # the block is a call, and a call carries a marking.
    def call_tree_nodes(block)
      block.body.each_with_index.filter_map do |raw, index|
        text = raw.sub(TREE_GLYPHS, '').rstrip
        next if text.strip.empty? || text.start_with?('# ')

        CallNode.new(line: block.from + 1 + index,
                     name: call_tree_object(text.split(/\s+/).first.to_s),
                     marker: text[CALL_TREE_MARKER, 1]&.downcase,
                     text: text.strip)
      end
    end

    # `Billing::PeriodCutOff#open?` and `Charge.create!` both name an object and a way
    # into it. The object is what section 4 lists, so that is what is compared.
    def call_tree_object(token)
      token.split('#').first.to_s.sub(/\.[A-Za-z_]\w*[?!]?\z/, '').sub(/[(,;:]+\z/, '')
    end

    def check_call_tree_markings(nodes)
      return if @created_objects.nil? && @changed_objects.nil?

      created = Array(@created_objects).map(&:first)
      changed = Array(@changed_objects).map(&:first)

      nodes.each do |node|
        if node.marker.nil?
          error('call-tree-unmarked', node.line,
                "this call carries no marking: #{node.text[0, 60].inspect}. End the line with NEW, " \
                'CHANGED or unchanged, so a reader can see which of these the change touches')
          next
        end

        in_created = created.any? { |name| same_object?(name, node.name) }
        in_changed = changed.any? { |name| same_object?(name, node.name) }
        report_marking(node, in_created, in_changed)
      end
    end

    def report_marking(node, in_created, in_changed)
      case node.marker
      when 'new'
        return if in_created

        error('call-tree-marking', node.line,
              "#{node.name} is marked NEW in the call tree and section 4.1 does not create it. " \
              'Add it to 4.1, or mark the call CHANGED or unchanged')
      when 'changed'
        return if in_changed

        error('call-tree-marking', node.line,
              "#{node.name} is marked CHANGED in the call tree and section 4.2 does not change it. " \
              'Add it to 4.2, or mark the call NEW or unchanged')
      else
        return unless in_created || in_changed

        error('call-tree-marking', node.line,
              "#{node.name} is marked unchanged in the call tree and section 4 " \
              "#{in_created ? 'creates' : 'changes'} it. One of the two is wrong")
      end
    end

    # `PeriodCutOff` in the tree is the same object as `Billing::PeriodCutOff` in
    # section 4. Writing the namespace on every node makes a wide tree unreadable,
    # so the short form is accepted.
    def same_object?(declared, node)
      return false if declared.to_s.empty? || node.to_s.empty?

      declared == node || declared.end_with?("::#{node}")
    end

    def check_objects_reached(tree)
      text = doc.text_of(tree)

      (Array(@created_objects) + Array(@changed_objects)).each do |name, line|
        next if name.to_s.empty? || named_in?(text, name)

        error('object-not-in-call-tree', line,
              "#{name} is created or changed in section 4 and appears nowhere in the call tree. " \
              'Put it in the tree, or write one line there saying what calls it and why it is off ' \
              'this path')
      end
    end

    def named_in?(text, name)
      return true if text.include?(name)

      short = name.split('::').last.to_s
      short != name && !short.empty? && text.include?(short)
    end

    def check_scenarios(logic, traces)
      unless traces
        error('scenarios-missing', logic.heading_line,
              'section 7 has no scenario traces subsection. Write one trace per path through the ' \
              'call tree, naming the decision-table rows it walks and the cases that prove it')
        return
      end

      labels = scenario_labels(traces)
      if labels.empty?
        error('scenarios-missing', traces.heading_line,
              'the scenario traces subsection has no scenario in it. Label each one S1, S2 and so ' \
              'forth, with what is true in that case')
        return
      end

      @stats[:scenarios] = labels.size
      if labels.size > MAX_SCENARIOS
        error('scenarios-too-many', traces.heading_line,
              "there are #{labels.size} scenarios, over #{MAX_SCENARIOS}. Group the cases that take " \
              'the same path through the tree, or the change is too big for one document')
      end

      blocks = doc.code_blocks_within(traces)
      labels.each_with_index do |label, index|
        stop = labels[index + 1] ? labels[index + 1].line - 1 : traces.to
        check_one_scenario(label, blocks.select { |b| b.from > label.line && b.from <= stop })
      end

      check_tables_traced(traces)
    end

    def scenario_labels(traces)
      (traces.from..traces.to).filter_map do |line|
        next if doc.in_code?(line)

        text = doc.lines[line - 1].to_s
        match = SCENARIO_LABEL.match(text)
        next unless match

        Scenario.new(line: line, id: match[1], text: text.strip)
      end
    end

    def check_one_scenario(label, blocks)
      missing = []
      missing << 'no decision-table row' unless label.text.match?(/\bT\d+\b/)
      missing << 'no test case' unless label.text.match?(/\bC\d+\b/)

      unless missing.empty?
        error('scenario-untraced', label.line,
              "#{label.id} names #{missing.join(' and ')}. Put the rows it walks and the cases that " \
              'prove it on the label, so a reader can tell whether this path is tested')
      end

      if blocks.empty?
        error('scenario-no-diagram', label.line,
              "#{label.id} has no diagram under it. A scenario without one is a sentence claiming an " \
              'order of calls that nobody drew')
        return
      end

      blocks.each { |block| check_scenario_diagram(label, block) }
    end

    def check_scenario_diagram(label, block)
      unless doc.lines[block.from - 1].to_s.match?(/mermaid/i)
        warning('scenario-diagram-not-mermaid', block.from,
                "the diagram for #{label.id} is not marked as a mermaid block, so it stays as text " \
                'wherever the document is rendered')
      end

      return unless block.size > MAX_SCENARIO_DIAGRAM_LINES

      error('scenario-diagram-too-long', block.from,
            "the diagram for #{label.id} is #{block.size} lines, over #{MAX_SCENARIO_DIAGRAM_LINES}. " \
            'A trace this long is two paths drawn as one — split the scenario')
    end

    def check_tables_traced(traces)
      text = doc.text_of(traces)

      @decision_table_ids.each do |id|
        next if text.match?(/\b#{Regexp.escape(id)}\b/)

        warning('table-not-in-scenario', traces.heading_line,
                "#{id} has no scenario, so nothing shows the path the code takes for its rows")
      end
    end

    # --- pseudocode and interface listings --------------------------------

    def check_pseudocode
      check_interface_listing_length(doc.section(5))
      check_logic_blocks(doc.section(7))
    end

    def check_interface_listing_length(interfaces)
      return unless interfaces

      doc.code_blocks_within(interfaces).each do |block|
        next unless block.size > MAX_INTERFACE_LINES

        error('interface-too-long', block.from,
              "this interface listing is #{block.size} lines, over #{MAX_INTERFACE_LINES}. " \
              'The object does more than one thing — split it')
      end
    end

    # Section 7 holds the call tree, the scenario diagrams and the pseudocode.
    # Only the third is pseudocode, and counting the other two against the
    # three-block cap fails every document that draws its call flow.
    def pseudocode_blocks(logic)
      named = doc.subsection(PSEUDOCODE_SUBSECTION, within: logic)
      return doc.code_blocks_within(named) if named

      drawn = [CALL_TREE_SUBSECTION, SCENARIO_SUBSECTION]
              .filter_map { |pattern| doc.subsection(pattern, within: logic) }
      doc.code_blocks_within(logic).reject { |block| drawn.any? { |part| part.covers?(block.from) } }
    end

    def check_logic_blocks(logic)
      return unless logic

      blocks = pseudocode_blocks(logic)
      if blocks.size > MAX_PSEUDOCODE_BLOCKS
        error('pseudocode-too-many', logic.heading_line,
              "section 7 has #{blocks.size} pseudocode blocks, over #{MAX_PSEUDOCODE_BLOCKS}. " \
              'This is an implementation with headings')
      end

      blocks.each do |block|
        next unless block.size > MAX_PSEUDOCODE_LINES

        error('pseudocode-too-long', block.from,
              "this pseudocode block is #{block.size} lines, over #{MAX_PSEUDOCODE_LINES}. " \
              'Cut the plumbing until only the decisions are left')
      end

      (logic.from..logic.to).each do |line|
        doc.lines[line - 1].to_s.scan(/\bT\d+\b/).uniq.each do |id|
          next if @decision_table_ids.include?(id)

          error('unknown-table-reference', line,
                "#{id} is referenced here but section 6 has no decision table with that id")
        end
      end
    end

    # --- build order ------------------------------------------------------

    def check_pieces
      section = doc.section(9)
      return unless section

      pieces = doc.headings_within(section, level: 3)
      if pieces.empty?
        error('pieces-missing', section.heading_line,
              'section 9 has no numbered pieces. Each piece is a `### ` heading with its own verify steps')
        return
      end

      @stats[:pieces] = pieces.size

      pieces.each_with_index do |piece, i|
        stop = pieces[i + 1] ? pieces[i + 1].line - 1 : section.to
        text = doc.lines[(piece.line - 1)...stop].to_a.join("\n")
        %w[development production].each { |where| check_verify_step(piece, text, where) }
      end
    end

    def check_verify_step(piece, text, where)
      label = "Verify in #{where}"
      match = text.match(/#{label}:\*{0,2}[ \t]*(?<value>.*)$/)

      if match.nil?
        error('piece-no-verify', piece.line,
              "#{piece.text.inspect} has no \"#{label}\" line. A piece nobody can verify in " \
              "#{where} is not a piece — merge it into one that can be")
      elsif match[:value].strip.empty?
        error('piece-no-verify', piece.line,
              "#{piece.text.inspect} has a \"#{label}\" label with nothing after it")
      end
    end

    # --- language ---------------------------------------------------------

    def check_language
      checkable_units.each do |line, text|
        stripped = doc.strip_markup(text)

        PLACEHOLDERS.each do |pattern, what|
          next unless stripped.match?(pattern)

          error('placeholder', line,
                "#{what.inspect} is a decision handed to whoever implements this, without telling them")
        end

        SELF_REFERENCES.each do |pattern, what|
          next unless stripped.match?(pattern)

          error('self-reference', line,
                "#{what.inspect} — restate the condition here. Sections and rows get read on their own")
        end

        BANNED_WORDS.each do |pattern, what|
          next unless stripped.match?(pattern)

          error('banned-word', line,
                "#{what.inspect} hides the mechanism. Say what reads what and decides what")
        end

        JARGON_WORDS.each do |pattern, what|
          next unless stripped.match?(pattern)

          warning('jargon', line, "#{what.inspect} — use the plain word")
        end
      end

      check_long_sentences
      check_citations_exist
    end

    # Prose arrives as paragraphs with the wrapped lines joined, because every
    # pattern in this section is more than one word and the document is hard-wrapped
    # at about 100 columns. Checking one physical line at a time reported
    # "add validation / that the period start is the first of the month" as a placeholder, and did
    # not report "as described / above" at all.
    #
    # Table rows and headings are added one at a time. They are not prose, and each
    # one is read on its own.
    def checkable_units
      appendix = doc.appendix
      units = doc.paragraphs.map { |p| [p.from, p.text] }

      doc.tables.reject { |t| appendix&.covers?(t.from) }.each do |table|
        units << [table.from, doc.lines[table.from - 1].to_s]
        table.rows.each { |row| units << [row.line, doc.lines[row.line - 1].to_s] }
      end

      first = doc.sections.first
      doc.headings.each do |heading|
        next if appendix&.covers?(heading.line)
        next unless first && heading.line >= first.from

        units << [heading.line, heading.text]
      end

      units.sort_by(&:first)
    end

    def check_long_sentences
      doc.sentences.each do |line, text, words|
        next unless words > LONG_SENTENCE_WORDS

        warning('long-sentence', line,
                "#{words} words: #{text.split(/\s+/).first(8).join(' ')}... — usually two sentences")
      end
    end

    def check_citations_exist
      found = doc.lines.each_with_index.count { |text, i| !doc.in_code?(i + 1) && text.match?(CITATION) }
      @stats[:citations] = found
      return if found.positive?
      return if doc.header_text.match?(%r{\*\*Repo:\*\*\s*(none|n/a)}i)

      warning('no-citations', 1,
              'the document contains no path:line citation. Every claim about existing code needs one')
    end
  end
end
