#!/usr/bin/env ruby
# frozen_string_literal: true

# Resolves every `path:line` in a research document against the code and prints the
# line it landed on, so a claim can be checked against the thing it cites.
#
#   ruby verify_citations.rb --doc DOC.md --repo . [--at SHA]
#
# Exits non-zero when any citation does not resolve. That is the point: a document
# with a citation pointing at nothing must not reach the reader, because a broken
# citation still reads as evidence.
#
# stdlib only; no bundler, no gems.

require 'optparse'
require 'json'

$LOAD_PATH.unshift(File.expand_path('lib', __dir__))
require 'codebase_research/citations'

opts = { doc: nil, repo: '.', at: nil, json: false, warn_only: false, show_ok: false, near: 3 }
OptionParser.new do |o|
  o.banner = 'Usage: ruby verify_citations.rb --doc PATH --repo PATH [--at SHA]'
  o.on('--doc PATH', 'The research document to check (required)') { |v| opts[:doc] = v }
  o.on('--repo PATH', 'The repository it cites (default: .)') { |v| opts[:repo] = v }
  o.on('--at SHA', 'Resolve against this commit instead of the working tree') { |v| opts[:at] = v }
  o.on('--near N', Integer, 'How far to look for a claim\'s words around a cited line (default 3)') do |v|
    opts[:near] = v
  end
  o.on('--show-ok', 'Print the resolved line for every citation, not just the broken ones') { opts[:show_ok] = true }
  o.on('--warn-only', 'Always exit 0') { opts[:warn_only] = true }
  o.on('--json', 'Machine-readable output') { opts[:json] = true }
end.parse!(ARGV)
opts[:doc] ||= ARGV.shift

abort('error: --doc PATH is required') if opts[:doc].to_s.strip.empty?
abort("error: --doc #{opts[:doc].inspect} is not a file") unless File.file?(opts[:doc])

text = File.read(opts[:doc])
checker = CodebaseResearch::Citations.new(repo: opts[:repo], at: opts[:at])
citations = checker.parse(text)
results = checker.resolve(citations)
broken = results.reject { |r| r.status == :ok }
placeholders = checker.placeholders(text)
mismatches = checker.token_mismatches(text, results, near: opts[:near])
top_of_file = checker.top_of_file_citations(results)
file_only = checker.file_only_mentions(text)
uncited = checker.uncited_bullets(text)

if opts[:json]
  puts JSON.pretty_generate(
    doc: opts[:doc], repo: File.expand_path(opts[:repo]), at: opts[:at],
    total: results.size, ok: results.size - broken.size,
    broken: broken.map do |r|
      { doc_line: r.citation.doc_line, raw: r.citation.raw, status: r.status, detail: r.detail }
    end,
    resolved: results.select { |r| r.status == :ok }.map do |r|
      { doc_line: r.citation.doc_line, raw: r.citation.raw, text: r.text }
    end,
    placeholders: placeholders.map { |c| { doc_line: c.doc_line, raw: c.raw } },
    token_mismatches: mismatches.map do |m|
      { doc_line: m.citation.doc_line, raw: m.citation.raw, token: m.token, found_at: m.found_at }
    end,
    top_of_file: top_of_file.map { |r| { doc_line: r.citation.doc_line, raw: r.citation.raw } },
    file_only_mentions: file_only.map { |line, path| { doc_line: line, path: path } },
    uncited_bullets: uncited.map { |line, txt| { doc_line: line, text: txt } }
  )
  exit(broken.empty? || opts[:warn_only] ? 0 : 1)
end

STATUS_LABEL = {
  missing_file: 'NO SUCH FILE',
  wrong_path: 'WRONG PATH',
  line_out_of_range: 'LINE DOES NOT EXIST',
  empty_file: 'FILE IS EMPTY'
}.freeze

puts "# Citation check — #{File.basename(opts[:doc])}"
puts
puts "repo: #{File.expand_path(opts[:repo])}"
puts(opts[:at] ? "at:   #{opts[:at]}" : 'at:   the working tree as it is right now')
puts "#{results.size} citation(s) with a line number, #{results.size - broken.size} resolved, #{broken.size} broken."
if placeholders.any?
  puts "#{placeholders.size} example citation(s) skipped as placeholders " \
       "(#{placeholders.map(&:raw).uniq.join(', ')}) — the document's own explanation of its format."
end
puts

if broken.any?
  puts '## Broken — fix or remove each one before anyone reads this document'
  puts
  broken.each do |r|
    puts format('  doc:%-5d %-40s %s', r.citation.doc_line, r.citation.raw,
                "#{STATUS_LABEL[r.status]}#{r.detail ? " — #{r.detail}" : ''}")
  end
  puts
end

if opts[:show_ok]
  puts '## Resolved — read each line against the claim it is attached to'
  puts
  results.select { |r| r.status == :ok }.each do |r|
    puts format('  doc:%-5d %-40s %s', r.citation.doc_line, r.citation.raw, r.text)
  end
  puts
end

if mismatches.any?
  puts "## Resolves, but the claim's words are not on that line (#{mismatches.size})"
  puts '   The line exists, so nothing above caught these. Open each one: a citation that is one or'
  puts '   two lines off still reads to a reviewer as verified evidence.'
  mismatches.each do |m|
    where = m.found_at ? "it is at line #{m.found_at}" : 'not found within range either'
    puts format('  doc:%-5d %-44s claim says `%s` — %s', m.citation.doc_line, m.citation.raw,
                m.token, where)
  end
  puts
end

if top_of_file.any?
  puts "## Pointing at the top of a long file (#{top_of_file.size})"
  puts '   Line 1 of a Ruby file is a magic comment. These are file mentions with a line number'
  puts '   bolted on — cite the line where the claim actually lives.'
  top_of_file.each { |r| puts format('  doc:%-5d %-44s %s', r.citation.doc_line, r.citation.raw, r.text) }
  puts
end

if file_only.any?
  puts "## Named without a line number (#{file_only.size})"
  puts '   Weaker evidence: a reader cannot check a whole file against a sentence. Add the line'
  puts '   where the claim actually lives, or say why the whole file is the point.'
  file_only.first(20).each { |line, path| puts format('  doc:%-5d %s', line, path) }
  puts "  … and #{file_only.size - 20} more" if file_only.size > 20
  puts
end

if uncited.any?
  puts "## Bullets that assert something and cite nothing (#{uncited.size})"
  puts '   Check each: either add the path:line, or label it UNVERIFIED / CLAIMED by <source> /'
  puts '   ASSUMPTION. This list is a heuristic — a bullet that is genuinely a summary of cited'
  puts '   material above it is fine.'
  uncited.first(15).each { |line, txt| puts format('  doc:%-5d %s', line, txt[0, 96]) }
  puts "  … and #{uncited.size - 15} more" if uncited.size > 15
  puts
end

if results.empty?
  puts 'No citations found at all. Either this document is not a research document, or it is'
  puts 'asserting things about code without pointing at any of it.'
end

exit(broken.empty? || opts[:warn_only] ? 0 : 1)
