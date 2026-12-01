#!/usr/bin/env ruby
# frozen_string_literal: true

# Checks a change-spec document for the things a script can check: required
# sections, the prose budget, code names leaking into the plain-words summary,
# empty table cells, OPEN ids that go nowhere, requirements with no test, new
# objects with no interface, changed objects with no contract answer, objects the
# call tree never reaches, scenarios with no diagram, pieces with no verify step,
# the size caps, and the words that hide the mechanism.
#
# Stdlib only. No bundler, no gems, no particular working directory.

require 'optparse'
$LOAD_PATH.unshift File.expand_path('lib', __dir__)
require 'change_spec/checks'

options = { prose_budget: 1200, summary_budget: 200, errors_only: false }

parser = OptionParser.new do |o|
  o.banner = 'Usage: ruby spec_check.rb <document.md> [options]'
  o.on('--prose-budget N', Integer, 'Word budget for the prose (default 1200)') { |v| options[:prose_budget] = v }
  o.on('--summary-budget N', Integer, 'Word budget for section 1.1 (default 200)') { |v| options[:summary_budget] = v }
  o.on('--errors-only', 'Hide the warnings') { options[:errors_only] = true }
  o.on('-h', '--help', 'Show this message') do
    puts o
    puts
    puts 'Exit status: 0 when there are no errors, 1 when there are, 2 when the file cannot be read.'
    exit 0
  end
end
parser.parse!

path = ARGV.shift
if path.nil?
  warn parser.banner
  exit 2
end

unless File.file?(path)
  warn "spec_check: no such file: #{path}"
  exit 2
end

document = ChangeSpec::Document.read(path)
checks = ChangeSpec::Checks.new(document,
                               prose_budget: options[:prose_budget],
                               summary_budget: options[:summary_budget]).run

stats = checks.stats

def counted(stats, key, label, suffix = nil)
  value = stats[key]
  return nil if value.nil?

  "#{label} #{value}#{suffix}"
end

puts "change-spec check — #{path}"
summary = [
  counted(stats, :prose_words, 'prose', "/#{options[:prose_budget]} words"),
  counted(stats, :summary_words, 'summary', "/#{options[:summary_budget]} words"),
  counted(stats, :requirements, 'requirements'),
  counted(stats, :open_ids, 'open'),
  counted(stats, :objects_created, 'new objects'),
  counted(stats, :objects_changed, 'changed objects'),
  counted(stats, :decision_tables, 'decision tables'),
  counted(stats, :scenarios, 'scenarios'),
  counted(stats, :test_cases, 'test cases'),
  counted(stats, :pieces, 'pieces'),
  counted(stats, :citations, 'cited lines')
].compact
puts summary.join(' · ') unless summary.empty?
puts

def report(title, findings)
  return if findings.empty?

  puts "#{title} (#{findings.size})"
  width = findings.map { |f| f.code.length }.max
  findings.each do |finding|
    puts format('  L%-5d %-*s  %s', finding.line, width, finding.code, finding.message)
  end
  puts
end

report('ERRORS', checks.errors)
report('WARNINGS', checks.warnings) unless options[:errors_only]

if checks.errors.empty?
  puts "no errors#{checks.warnings.empty? ? '' : ", #{checks.warnings.size} warnings to look at"}"
  exit 0
end

puts "#{checks.errors.size} errors, #{checks.warnings.size} warnings"
exit 1
