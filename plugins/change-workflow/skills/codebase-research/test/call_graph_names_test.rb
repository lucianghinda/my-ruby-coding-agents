# frozen_string_literal: true

require_relative 'test_helper'
require 'codebase_research/call_graph_names'

# These encode observed facts about how rubydex 0.2.7 names things. If the gem
# changes shape, these are the tests that should fail rather than the call graph
# silently returning nothing.
class CallGraphNamesTest < Minitest::Test
  N = CodebaseResearch::CallGraphNames

  def test_a_singleton_receiver_reads_as_a_class_method_call
    assert_equal 'Foo::Bar.call', N.canonical('Foo::Bar::<Bar>', 'call')
    assert_equal 'Time.current', N.canonical('Time::<Time>', 'current')
    assert_equal 'Billing::Actions::Reactions::PlanChanged.new',
                 N.canonical('Billing::Actions::Reactions::PlanChanged::<PlanChanged>', 'new')
  end

  def test_a_plain_receiver_reads_as_an_instance_method_call
    assert_equal 'Billing::ProrationResolver#context',
                 N.canonical('Billing::ProrationResolver', 'context')
    assert_equal 'Object#expect', N.canonical('Object', 'expect')
  end

  # Operator and bracket method names come through as-is; they must not be mangled.
  def test_operator_method_names_survive
    assert_equal 'Invoice::STATUS.[]', N.canonical('Invoice::STATUS::<STATUS>', '[]')
    assert_equal 'Foo#||', N.canonical('Foo', '||')
  end

  def test_definition_names_lose_the_empty_parameter_list
    assert_equal 'Foo::Bar#call', N.canonical_def('Foo::Bar#call()')
    assert_equal 'Foo::Bar.build', N.canonical_def('Foo::Bar::<Bar>#build()')
    assert_equal 'Foo::Bar#call', N.canonical_def('Foo::Bar#call')
  end

  def test_a_definition_name_with_no_owner_is_left_alone
    assert_equal 'top_level_thing', N.canonical_def('top_level_thing()')
  end

  def test_owner_of_splits_on_either_separator
    assert_equal 'Foo::Bar', N.owner_of('Foo::Bar#call')
    assert_equal 'Foo::Bar', N.owner_of('Foo::Bar.call')
  end

  def test_a_bare_class_target_matches_every_method_on_it
    match = N.matcher('Foo::Bar')

    assert match.call('Foo::Bar#call')
    assert match.call('Foo::Bar.new')
    refute match.call('Foo::BarBaz#call'), 'must not match a class whose name merely starts the same'
    refute match.call('Other::Foo::Bar#call')
  end

  def test_a_class_method_target_matches_exactly
    match = N.matcher('Foo::Bar.call')

    assert match.call('Foo::Bar.call')
    refute match.call('Foo::Bar#call')
    refute match.call('Foo::Bar.called')
  end

  def test_an_instance_method_target_matches_exactly
    match = N.matcher('Foo::Bar#call')

    assert match.call('Foo::Bar#call')
    refute match.call('Foo::Bar.call')
  end

  def test_a_bare_method_name_matches_any_receiver
    hash_match = N.matcher('#call')
    dot_match = N.matcher('.call')

    assert hash_match.call('Foo::Bar#call')
    assert hash_match.call('Totally::Different#call')
    refute hash_match.call('Foo::Bar.call')
    assert dot_match.call('Foo::Bar.call')
  end

  # A namespace ending in a constant looks like a class-method target unless the
  # separator is `::`, so this is the case most likely to be got wrong.
  def test_a_namespace_is_not_mistaken_for_a_class_method
    match = N.matcher('Foo::Bar::Baz')

    assert match.call('Foo::Bar::Baz#call')
    assert match.call('Foo::Bar::Baz.new')
  end

  def test_whitespace_around_a_target_is_ignored
    assert N.matcher('  Foo::Bar#call  ').call('Foo::Bar#call')
  end
end
