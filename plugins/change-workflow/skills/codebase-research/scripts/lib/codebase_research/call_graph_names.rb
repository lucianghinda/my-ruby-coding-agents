# frozen_string_literal: true

module CodebaseResearch
  # Translation between how rubydex names things and how a Ruby developer writes
  # them. Kept apart from call_graph.rb so it can be unit-tested without the
  # rubydex gem installed — these three functions encode observed facts about the
  # index's naming, which is exactly the knowledge that rots silently when the gem
  # changes shape.
  #
  # rubydex names a singleton class `Foo::Bar::<Bar>`, so the call `Foo::Bar.baz`
  # arrives as receiver `Foo::Bar::<Bar>` and method `baz`. A method definition's
  # declaration name arrives fully qualified with an empty parameter list:
  # `Foo::Bar#call()`.
  module CallGraphNames
    SINGLETON = /\A(.+)::<[^>]+>\z/

    module_function

    # A receiver name plus a method name, as a developer would write the call.
    def canonical(receiver_name, method_name)
      owner = receiver_name.to_s
      match = owner.match(SINGLETON)
      match ? "#{match[1]}.#{method_name}" : "#{owner}##{method_name}"
    end

    # A definition's declaration name, folded the same way.
    def canonical_def(name)
      stripped = name.to_s.sub(/\(\)\z/, '')
      owner, separator, method_name = stripped.rpartition('#')
      return stripped if separator.empty?

      canonical(owner, method_name)
    end

    # The class part of a canonical key, for telling an edge inside the class from
    # one that crosses its boundary.
    def owner_of(key)
      key.to_s.split(/[#.]/).first
    end

    # Turns a user-supplied target into a predicate over canonical keys.
    #   'Foo::Bar'      -> every method on Foo::Bar
    #   'Foo::Bar.baz'  -> that class method only
    #   'Foo::Bar#baz'  -> that instance method only
    #   '#baz' / '.baz' -> that method name on any receiver
    def matcher(target)
      t = target.to_s.strip
      return ->(key) { key.end_with?(t) } if t.start_with?('#', '.')
      return ->(key) { key == t } if t.include?('#') || t.match?(/\.[^.:]+\z/)

      ->(key) { key.start_with?("#{t}#", "#{t}.") }
    end
  end
end
