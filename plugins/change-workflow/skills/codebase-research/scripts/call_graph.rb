#!/usr/bin/env ruby
# frozen_string_literal: true

# Method-level call graph for the codebase-research skill.
#
# The rubydex MCP server exposes constant references only, so through MCP the best
# question you can ask is "which files mention this class". The rubydex GEM
# exposes `Document#method_references`, and each reference carries a resolved
# receiver type — so combined with the line span of every method definition you can
# attribute each call site to the method containing it and get real
# caller -> callee edges.
#
# Needs the rubydex gem installed, but not a bundle and not your working directory:
#
#   ruby <pkg>/scripts/call_graph.rb --repo . --target 'Billing::RenewSubscription.call'
#
# Target forms:
#   'Foo::Bar.baz'   a class method    (rubydex keys the receiver as Foo::Bar::<Bar>)
#   'Foo::Bar#baz'   an instance method
#   'Foo::Bar'       every method on that class the index has edges for
#   '.baz' / '#baz'  every method of that name, whatever the receiver
#
# WHAT THIS CANNOT SEE — read this before trusting an empty result. An edge exists
# only where rubydex resolved the receiver's TYPE. It resolves an explicit constant
# receiver (`Foo::Bar.call`) and a receiver whose type it knows from a Sorbet
# signature or an attr_reader. It does NOT resolve a call on a plain local variable
# of unknown type, and it attributes a call site only when that site sits inside a
# `def` — so calls from RSpec blocks, class bodies, and top-level code are absent.
# "No callers found" means "no RESOLVED callers", never "nothing calls this".

require 'optparse'

opts = { repo: '.', targets: [], max: 40, quiet: false, scope: nil }
OptionParser.new do |o|
  o.banner = 'Usage: ruby call_graph.rb --repo PATH --target "Foo::Bar.baz" [--target ...]'
  o.on('--repo PATH', 'Workspace to index (default: .)') { |v| opts[:repo] = v }
  o.on('--target FQN', 'Foo::Bar.baz | Foo::Bar#baz | Foo::Bar | #baz (repeatable)') { |v| opts[:targets] << v }
  o.on('--max N', Integer, 'Max edges listed per direction before truncating (default 40)') { |v| opts[:max] = v }
  o.on('--external', 'Only edges that cross the class boundary (the blast radius)') { opts[:scope] = :external }
  o.on('--internal', 'Include edges inside the class too') { opts[:scope] = :all }
  o.on('--quiet', 'Suppress the coverage preamble') { opts[:quiet] = true }
end.parse!(ARGV)
opts[:targets] += ARGV

abort('error: --target is required (e.g. --target "Billing::RenewSubscription.call")') if opts[:targets].empty?

HOW_TO_RUN = <<~MSG.chomp
         Install the rubydex gem, then run it from anywhere:
           ruby #{__FILE__} --repo . --target '...'
         If the gem is genuinely unavailable, the structural layer falls back to the constant-level MCP
         tools — say so in the document rather than reporting an empty graph.
MSG

begin
  require 'rubydex'
rescue LoadError => e
  abort("error: the rubydex gem is not available (#{e.message}).\n#{HOW_TO_RUN}")
end

$LOAD_PATH.unshift(File.expand_path('lib', __dir__))
require 'codebase_research/call_graph_names'
Names = CodebaseResearch::CallGraphNames

workspace = File.realpath(opts[:repo])

# `index_workspace` reads the workspace's Gemfile.lock to find its dependency paths, and it
# asks Bundler — which locates the Gemfile from the PROCESS working directory, not from
# `workspace_path`. Without this chdir the script only works when you have already cd'd into
# the repo. With it, plain `ruby` from anywhere works and `bundle exec` is unnecessary.
# One caveat: under `bundle exec`, BUNDLE_GEMFILE is set and wins over the working
# directory, so pointing --repo at a DIFFERENT repo than the bundle reads the wrong lockfile.
# Run it with plain `ruby` and that cannot happen.
Dir.chdir(workspace)

t0 = Process.clock_gettime(Process::CLOCK_MONOTONIC)
graph = Rubydex::Graph.new(workspace_path: workspace)
begin
  graph.index_workspace
  graph.resolve
rescue StandardError => e
  abort("error: rubydex could not index #{workspace} " \
        "(#{e.class}: #{e.message.lines.first.to_s.strip}).\n#{HOW_TO_RUN}")
end

docs = graph.documents.to_a.filter_map do |doc|
  path = doc.uri.to_s.start_with?('file://') ? doc.uri.delete_prefix('file://') : nil
  [doc, path] if path&.start_with?(workspace)
end

# `Rubydex::Location#start_line` is 0-BASED; `location.to_display.start_line` is 1-based and
# agrees with Prism and with what an editor shows. Attribution compares raw value to raw
# value so it is correct either way, but every line number printed for a human has to come
# from `to_display` or the document cites the line above the real one.
def display_line(location) = location.to_display.start_line

# Every method definition's line span, so a call site can be attributed to the
# method enclosing it. `max_by(start)` later picks the innermost of nested spans.
spans_by_file = {}
docs.each do |doc, path|
  spans_by_file[path] = doc.definitions.grep(Rubydex::MethodDefinition).map do |d|
    [d.location.start_line, d.location.end_line, Names.canonical_def(d.declaration&.name || d.name)]
  end
end

# One pass builds both directions.
callers_of = Hash.new { |h, k| h[k] = [] }
calls_from = Hash.new { |h, k| h[k] = [] }
sites = resolved = attributed = 0

docs.each do |doc, path|
  spans = spans_by_file[path] || []
  doc.method_references.each do |ref|
    sites += 1
    receiver = ref.receiver
    next unless receiver

    resolved += 1
    line = ref.location.start_line
    enclosing = spans.select { |s, e, _| s <= line && line <= e }.max_by { |s, _, _| s }
    next unless enclosing

    attributed += 1
    shown = display_line(ref.location)
    callee = Names.canonical(receiver.name, ref.name)
    callers_of[callee] << [enclosing[2], path, shown]
    calls_from[enclosing[2]] << [callee, path, shown]
  end
end

# The class each target belongs to, for the structural section below.
target_classes = opts[:targets].filter_map do |t|
  next if t.to_s.start_with?('#', '.')

  t.to_s.strip.sub(/[#.][^#.]*\z/, '')
end.uniq

# Constant-level references, the thing the MCP server would give — collected here
# instead so they come from the repo passed in `--repo`, not from whatever
# directory the MCP server happens to be indexing. Only the targets are kept; the
# full set runs to about a million entries, most of them inside gems.
refs_by_class = Hash.new { |h, k| h[k] = [] }
unless target_classes.empty?
  graph.constant_references.each do |ref|
    name = begin
      ref.declaration&.name
    rescue StandardError
      nil
    end
    next unless name && target_classes.include?(name.to_s)

    path = ref.location.uri.to_s.delete_prefix('file://')
    next unless path.start_with?(workspace)

    refs_by_class[name.to_s] << [path, display_line(ref.location)]
  end
end
t1 = Process.clock_gettime(Process::CLOCK_MONOTONIC)

def rel(path, workspace) = path.delete_prefix("#{workspace}/")

def spec_path?(path) = path.match?(%r{/(spec|test)/}) || path.match?(/_(spec|test)\.rb\z/)

SWEEPABLE = 150

# How many times the bare method name appears in Ruby files at all. The resolved edges are a
# floor and this is the ceiling; the gap between them is exactly what the string sweep has to
# cover. Saying "none resolved" without a number leaves you unable to judge whether that
# means "nothing calls it" or "the index cannot see any of its 40 callers".
def name_occurrences(name)
  return nil if name.to_s.empty?

  # -w treats the name as a whole word, but a trailing ?, ! or = is not a word character, so
  # git would never match those names with it.
  word = name.match?(/[?!=\]]\z/) ? [] : ['-w']
  out = IO.popen(['git', 'grep', '-c', '-F', *word, '-e', name.to_s, '--', '*.rb'],
                 err: File::NULL, &:read)
  out.lines.sum { |line| line.rpartition(':').last.to_i }
rescue StandardError
  nil
end

def report_occurrences(name, resolved_count)
  total = name_occurrences(name)
  return if total.nil? || total <= 1

  if total > SWEEPABLE
    puts "  `#{name}` appears #{total} times in Ruby files — too common a name to sweep. Use the"
    puts '  constant-level references above, which name the class rather than the method.'
  elsif total > resolved_count + 1
    puts "  `#{name}` appears #{total} times in Ruby files against #{resolved_count} resolved " \
         "call site(s). Sweep the remainder — those receivers are untyped variables or chains:"
    puts "    git grep -n -w -e '#{name}' -- '*.rb'"
  end
end

# Where a declaration lives, if it lives in the workspace at all.
def definition_site(declaration, workspace)
  declaration&.definitions&.each do |d|
    path = d.location.uri.to_s.delete_prefix('file://')
    return [path, display_line(d.location)] if path.start_with?(workspace)
  end
  nil
rescue StandardError
  nil
end

# A class's ancestors, minus everything from outside the repo. A large Rails
# ancestor chain runs through Object, Kernel, and a dozen gem modules; the only
# ones that matter here are the ones whose source you could be changing —
# most of all the concern that actually provides the method you think you own.
def workspace_ancestors(graph, fqn, workspace)
  declaration = graph[fqn]
  return [] unless declaration

  declaration.ancestors.filter_map do |ancestor|
    next if ancestor.name.to_s == fqn

    site = definition_site(ancestor, workspace)
    [ancestor.name.to_s, site] if site
  end
rescue StandardError
  []
end

def workspace_descendants(graph, fqn, workspace)
  declaration = graph[fqn]
  return [] unless declaration

  declaration.descendants.filter_map do |descendant|
    next if descendant.name.to_s == fqn

    [descendant.name.to_s, definition_site(descendant, workspace)]
  end
rescue StandardError
  []
end

def render(label, edges, max, workspace)
  if edges.empty?
    puts "  #{label}: none resolved"
    return
  end

  shown = edges.uniq.sort_by { |name, path, line| [name.to_s, path, line] }
  puts "  #{label} (#{shown.size}):"
  shown.first(max).each { |name, path, line| puts format('    %-56s %s:%d', name, rel(path, workspace), line) }
  return unless shown.size > max

  puts "    … and #{shown.size - max} more (raise --max)."
  return unless shown.size > 50

  puts "    #{shown.size} is hub scale. Put the count in the document rather than pretending to have"
  puts '    enumerated them, and enumerate only the callers a change here could actually break.'
end

unless opts[:quiet]
  puts "# Call graph — #{workspace}"
  puts
  puts "Indexed #{docs.size} workspace files and built the graph in #{(t1 - t0).round(2)}s."
  puts "Call sites: #{sites}. Receiver type resolved: #{resolved}. " \
       "Attributed to a calling method: #{attributed}. Distinct callees with a caller: #{callers_of.size}."
  puts
  puts 'An edge exists only where rubydex resolved the receiver TYPE and the call sits inside a `def`.'
  puts 'Calls on an untyped local variable, and calls from RSpec blocks or class bodies, are NOT here.'
  puts '"None resolved" therefore means "none that the index can prove" — never "nothing calls this".'
  puts 'Still run the string sweep for what no index can see: listeners wired by event name, jobs'
  puts 'enqueued by string class name, `send` / `constantize`, STI `type` columns, serializers, SQL.'
  puts
end

opts[:targets].each do |target|
  match = Names.matcher(target)
  in_keys = callers_of.keys.select(&match).sort
  out_keys = calls_from.keys.select(&match).sort

  # Asking about a whole class is a blast-radius question — "what outside this
  # class reaches it" — and its own private helpers calling each other drown that
  # out. Asking about one method is a different question, so keep everything.
  bare_class = !target.to_s.match?(/[#.]/)
  scope = opts[:scope] || (bare_class ? :external : :all)
  keep = lambda do |edges, key|
    scope == :all ? edges : edges.reject { |other, _, _| Names.owner_of(other) == Names.owner_of(key) }
  end

  inbound = in_keys.filter_map { |k| [k, keep.call(callers_of[k], k)] unless keep.call(callers_of[k], k).empty? }
  outbound = out_keys.filter_map { |k| [k, keep.call(calls_from[k], k)] unless keep.call(calls_from[k], k).empty? }

  puts "## #{target}"
  # The structural picture first: where it lives, what provides its behaviour, what
  # inherits the change, and how many places name it at all.
  klass = target.to_s.strip.sub(/[#.][^#.]*\z/, '') unless target.to_s.start_with?('#', '.')
  if klass
    site = definition_site(graph[klass], workspace)
    puts format('  defined at %s:%d', rel(site[0], workspace), site[1]) if site

    ancestors = workspace_ancestors(graph, klass, workspace)
    if ancestors.any?
      puts "  inherits from, in this repo (#{ancestors.size}) — one of these may be what actually" \
           ' provides the method you think you own:'
      ancestors.first(opts[:max]).each { |name, s| puts format('    %-54s %s:%d', name, rel(s[0], workspace), s[1]) }
    end

    descendants = workspace_descendants(graph, klass, workspace)
    if descendants.any?
      puts "  inherited by (#{descendants.size}) — each one either overrides your change or gets it:"
      descendants.first(opts[:max]).each do |name, s|
        puts s ? format('    %-54s %s:%d', name, rel(s[0], workspace), s[1]) : "    #{name}"
      end
    end

    refs = refs_by_class[klass]
    if refs.any?
      specs, others = refs.uniq.partition { |path, _| spec_path?(path) }
      puts "  named by (constant-level): #{refs.uniq.size} places in this repo — " \
           "#{specs.size} in specs or tests, #{others.size} elsewhere"
      puts '    specs that may pin the behaviour being changed:'
      specs.uniq { |path, _| path }.first(opts[:max]).each { |path, line| puts "      #{rel(path, workspace)}:#{line}" }
      if others.any?
        puts '    elsewhere (check each — a file that names the class may not call the method):'
        others.first(opts[:max]).each { |path, line| puts "      #{rel(path, workspace)}:#{line}" }
      end
    end
  end

  # `Foo.new(args).call` attributes the edge to `.new`, because that is the only
  # part of the chain with a resolved receiver. So targeting the method you are
  # changing can report nothing while its real callers sit under a sibling — the
  # single most likely way to read this output wrong.
  sibling_hint_shown = false
  if inbound.empty? && klass
    # Only siblings reached from outside the class, and `.new` first — a chained
    # constructor is the usual culprit, and the class's own attr_readers calling
    # each other are noise here.
    siblings = callers_of.keys.select { |k| Names.owner_of(k) == klass }.filter_map do |sib|
      external = callers_of[sib].uniq.reject { |name, _, _| Names.owner_of(name) == klass }
      [sib, external] unless external.empty?
    end.sort_by { |sib, _| [sib.end_with?('.new') ? 0 : 1, sib] }

    if siblings.any?
      puts "  called by: no edge lands on #{target} itself, but #{siblings.size} sibling " \
           "#{siblings.size == 1 ? 'method is' : 'methods are'} reached from outside the class:"
      siblings.each do |sib, external|
        puts "    #{sib}"
        external.first(opts[:max]).each do |name, path, line|
          puts format('      %-52s %s:%d', name, rel(path, workspace), line)
        end
      end
      sibling_hint_shown = true
      method_name = target[/[^#.]+\z/]
      forwarder = siblings.find { |sib, _| sib == "#{klass}.#{method_name}" }
      if forwarder
        # The forwarding shape: a class-level entry point of the same name
        # instantiates the object and calls the instance method. Those sites are the real
        # callers of the method being changed, and the resolver only sees the class-level hop.
        puts "  `#{klass}.#{method_name}` is a class-level entry point of the same name — if it " \
             "instantiates and forwards (`def self.call(...) = new(...).call`), the sites above " \
             "ARE the callers of `#{target}`, one hop away."
      else
        puts "  If this class is called as `#{klass}.new(...).#{method_name}`, those ARE your " \
             "method's callers — the resolver attributes the whole chain to `.new`."
      end
    end
  end

  if inbound.empty? && outbound.empty?
    puts '  called by / calls: no resolved method-level edges.'
    puts '  (edges inside the class were hidden — pass --internal to see them)' if scope == :external
    base = target[/[A-Za-z_][A-Za-z0-9_]*\z/]
    near = (callers_of.keys + calls_from.keys).uniq.grep(/#{Regexp.escape(base)}/i).first(8) if base
    if near&.any?
      puts '  Names in the index that look close — check whether you meant one of these:'
      near.each { |n| puts "    #{n}" }
    end
    report_occurrences(base, 0)
    puts '  Fall through to the string sweep before concluding nothing calls it.'
    puts
    next
  end


  puts '  (edges inside the class hidden — pass --internal to see them)' if scope == :external

  inbound.each do |key, edges|
    puts "  ← #{key}"
    render('called by', edges, opts[:max], workspace)
  end
  puts '  called by: none resolved' if inbound.empty? && !sibling_hint_shown
  report_occurrences(target[/[^#.]+\z/], inbound.sum { |_, edges| edges.uniq.size })

  outbound.each do |key, edges|
    puts "  → #{key}"
    render('calls', edges, opts[:max], workspace)
  end
  puts '  calls: none resolved' if outbound.empty?

  puts
end
