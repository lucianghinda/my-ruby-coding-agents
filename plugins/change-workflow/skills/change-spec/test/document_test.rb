# frozen_string_literal: true

require_relative 'test_helper'

class DocumentTest < Minitest::Test
  include ChangeSpecTestHelpers

  def doc(text)
    ChangeSpec::Document.new(text)
  end

  def test_sections_are_numbered_and_ranged
    document = doc(valid_spec)

    assert_equal (1..11).to_a, document.sections.map(&:number).compact
    assert_equal 'Summary and scope', document.section(1).title
    assert_equal 'Test cases', document.section(8).title
    assert document.appendix
  end

  def test_a_section_ends_where_the_next_one_starts
    document = doc(valid_spec)
    two = document.section(2)
    three = document.section(3)

    assert_equal three.heading_line - 1, two.to
  end

  # The document shape reference is full of example headings inside code fences.
  # A parser that counts those reports a two-section document as having ten.
  def test_headings_inside_a_code_fence_are_not_headings
    document = doc(<<~MD)
      ## 1. Summary and scope

      ```
      ## 2. Requirements
      ### 6.1 Not a heading
      ```

      ## 11. Rollout and undo
    MD

    assert_equal [1, 11], document.sections.map(&:number)
  end

  def test_table_lines_inside_a_code_fence_are_not_a_table
    document = doc(<<~MD)
      ## 1. Summary and scope

      ```
      | a | b |
      |---|---|
      | 1 | 2 |
      ```
    MD

    assert_empty document.tables
  end

  def test_an_unclosed_fence_runs_to_the_end_of_the_file
    document = doc(<<~MD)
      ## 1. Summary and scope

      ```
      ## 2. Requirements
    MD

    assert_equal [1], document.sections.map(&:number)
  end

  def test_a_fence_closes_only_on_a_marker_at_least_as_long
    document = doc(<<~MD)
      ## 1. Summary and scope

      ````
      ```
      ## 2. Requirements
      ```
      ````

      ## 11. Rollout and undo
    MD

    assert_equal [1, 11], document.sections.map(&:number)
  end

  def test_tables_carry_their_headers_rows_and_caption
    table = doc(valid_spec).tables.find { |t| t.caption.to_s.include?('T1') }

    assert_equal ['#', 'Pays by invoice?', 'Period billed?', 'Action', 'Requirement'], table.headers
    assert_equal 3, table.rows.size
    assert_equal %w[1 no any], table.rows.first.cells.first(3)
    assert_equal 4, table.column(/requirement/i)
  end

  def test_a_table_with_no_rows_still_parses
    document = doc(<<~MD)
      ## 4. Objects

      | Object | Why |
      |---|---|
    MD

    assert_equal 1, document.tables.size
    assert_empty document.tables.first.rows
  end

  def test_cells_handles_missing_outer_pipes_and_keeps_empties
    document = doc('')

    assert_equal %w[a b], document.cells('| a | b |')
    assert_equal %w[a b], document.cells('a | b')
    assert_equal ['a', '', 'c'], document.cells('| a |  | c |')
  end

  def test_prose_excludes_tables_code_headings_and_the_appendix
    document = doc(<<~MD)
      # Title

      **Repo:** example-app

      ## 1. Summary and scope

      One two three four.

      | a | b |
      |---|---|
      | 1 | 2 |

      ```
      code words here
      ```

      ## Appendix — evidence

      appendix words are not counted
    MD

    assert_equal ['One two three four.'], document.prose_lines.map(&:last)
    assert_equal 4, document.prose_word_count
  end

  def test_subsection_stops_at_the_next_heading_of_the_same_level
    document = doc(valid_spec)
    summary = document.subsection(/1\.1/, within: document.section(1))

    refute_nil summary
    assert_operator summary.to, :<, document.section(1).to
    assert_includes document.text_of(summary), 'What is the problem?'
    refute_includes document.text_of(summary), 'Out of scope'
  end

  def test_word_count_strips_markup_and_link_targets
    document = doc('')

    assert_equal 3, document.count_words('**bold** `code` [link](http://example.com/very/long/path)')
  end

  def test_sentences_are_split_and_counted
    document = doc(<<~MD)
      ## 1. Summary and scope

      One two three. Four five six seven.
    MD

    assert_equal [['One two three.', 3], ['Four five six seven.', 4]],
                 document.sentences.map { |_, text, words| [text, words] }
  end

  def test_code_block_size_excludes_the_fences
    block = doc(valid_spec).code_blocks_within(doc(valid_spec).section(7)).first

    assert_equal 5, block.size
  end
end
