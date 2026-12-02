#!/usr/bin/env ruby
# frozen_string_literal: true

# Why the code is the way it is, from the only record every repository has.
#
#   ruby history.rb --repo . \
#                   --file app/models/subscription.rb --file app/services/billing/renew_subscription.rb
#   ruby history.rb --repo . --dir app/services/billing --since 1.year
#   ruby history.rb --repo . --lines app/models/account.rb:120-160
#
# Read the output with one rule in mind: a commit message says what the author
# INTENDED, which is not the same as what the code does. Treat every message as a
# claim by a named person on a known date — useful, checkable, and not proof. The
# code at the cited line is the proof.
#
# stdlib only; no bundler, no gems.

require 'optparse'

opts = { repo: '.', files: [], dir: nil, lines: nil, since: nil, max: 8,
         ticket: '[A-Z][A-Z0-9]{1,9}-\d+' }
OptionParser.new do |o|
  o.banner = 'Usage: ruby history.rb --repo PATH [--file PATH ...] [--dir PATH] [--lines PATH:A-B]'
  o.on('--repo PATH', 'Repository (default: .)') { |v| opts[:repo] = v }
  o.on('--file PATH', 'A file to trace (repeatable)') { |v| opts[:files] << v }
  o.on('--dir PATH', 'Rank the files in this directory by how often they change') { |v| opts[:dir] = v }
  o.on('--lines SPEC', 'PATH:START-END — the history of one method or block') { |v| opts[:lines] = v }
  o.on('--since WHEN', 'Window for --dir, e.g. 1.year or 2025-01-01') { |v| opts[:since] = v }
  o.on('--max N', Integer, 'Commits listed per file (default 8)') { |v| opts[:max] = v }
  o.on('--ticket REGEX', 'Ticket id pattern (default matches ids like ABC-123)') { |v| opts[:ticket] = v }
end.parse!(ARGV)
opts[:files] += ARGV

REPO = File.expand_path(opts[:repo])
abort("error: #{REPO} is not a directory") unless File.directory?(REPO)
if opts[:files].empty? && opts[:dir].nil? && opts[:lines].nil?
  abort('error: give at least one of --file, --dir or --lines')
end

TICKET = Regexp.new(opts[:ticket])
MR_REF = /(?:merge request|pull request|PR)\s*[!#](\d+)/i

def git(*args)
  IO.popen(['git', '-C', REPO, *args], err: File::NULL, &:read).to_s
rescue SystemCallError
  ''
end

def commits(path, limit: nil, since: nil)
  args = ['log', '--follow', '--date=short', '--format=%h%x1f%ad%x1f%an%x1f%s%x1f%b%x1e']
  args += ['-n', limit.to_s] if limit
  args += ['--since', since] if since
  git(*args, '--', path).split("\x1e").filter_map do |record|
    sha, date, author, subject, body = record.strip.split("\x1f")
    next unless sha

    { sha: sha, date: date, author: author.to_s, subject: subject.to_s, body: body.to_s }
  end
end

def tickets_in(commits)
  commits.flat_map { |c| "#{c[:subject]} #{c[:body]}".scan(TICKET) }
         .tally.sort_by { |_, n| -n }
end

def print_file(path, max)
  full = File.join(REPO, path)
  tracked = !git('ls-files', '--error-unmatch', '--', path).strip.empty?
  puts "## #{path}"
  unless tracked
    puts "  Not tracked by git#{File.exist?(full) ? ' (untracked file on disk)' : ' and not on disk'}." \
         ' No history to read.'
    puts
    return
  end

  all = commits(path)
  if all.empty?
    puts '  No commits touch this path. If it is new and uncommitted, the research describes code'
    puts '  that has never been reviewed — say that in the document.'
    puts
    return
  end

  first = all.last
  authors = all.map { |c| c[:author] }.tally.sort_by { |_, n| -n }
  puts "  #{all.size} commit(s), #{authors.size} author(s). " \
       "Created #{first[:date]} by #{first[:author]} — #{first[:subject][0, 70]}"
  puts "  Top authors: #{authors.first(3).map { |a, n| "#{a} (#{n})" }.join(', ')}"

  ids = tickets_in(all)
  if ids.any?
    puts "  Tickets in the history: #{ids.first(8).map { |id, n| n > 1 ? "#{id}×#{n}" : id }.join(', ')}"
    puts '  Read the ones that touch your question — the ticket carries the reason the commit does not.'
  else
    puts '  No ticket ids in any commit message here, so git alone will not tell you why.'
  end

  mrs = all.flat_map { |c| "#{c[:subject]} #{c[:body]}".scan(MR_REF).flatten }.uniq
  puts "  Merge requests: #{mrs.first(8).map { |n| "!#{n}" }.join(', ')}" if mrs.any?

  puts '  Most recent:'
  all.first(max).each do |c|
    puts format('    %-9s %-10s %-18s %s', c[:sha], c[:date], c[:author][0, 18], c[:subject][0, 78])
  end

  explains = all.find { |c| c[:body].to_s.strip.length > 120 }
  if explains
    puts "  Longest explanation is #{explains[:sha]} (#{explains[:date]}) — read it in full:"
    puts "    git -C #{REPO} show --stat #{explains[:sha]}"
  else
    puts '  No commit here has a message body worth reading. The reason this code exists is not'
    puts '  written down in git; look for it in the ticket, a comment, or a guideline file.'
  end
  puts
end

puts "# History — #{File.basename(REPO)}"
puts
puts 'A commit message is a claim about intent by a named person on a known date. It is evidence'
puts 'about WHY, never proof about WHAT — the code at the line is that. Label it that way in the'
puts 'document: "CLAIMED by commit abc1234 (2025-03-11)".'
puts

opts[:files].each { |path| print_file(path, opts[:max]) }

if opts[:dir]
  since = opts[:since] || '1.year'
  puts "## Churn under #{opts[:dir]} since #{since}"
  puts
  counts = git('log', '--since', since, '--name-only', '--format=', '--', opts[:dir])
           .lines.map(&:chomp).reject(&:empty?).tally.sort_by { |_, n| -n }
  if counts.empty?
    puts "  Nothing under #{opts[:dir]} changed in that window. Stable code — the map you draw of it"
    puts '  will stay true longer, and nobody currently in the team may remember why it is like that.'
  else
    puts '  The files that change most are where the behaviour actually lives, and where a change is'
    puts '  most likely to collide with someone else.'
    counts.first(20).each { |path, n| puts format('  %5d  %s', n, path) }
    puts "  … and #{counts.size - 20} more files touched" if counts.size > 20
  end
  puts
end

if opts[:lines]
  path, range = opts[:lines].split(':', 2)
  unless range&.match?(/\A\d+[-,]\d+\z/)
    abort("error: --lines wants PATH:START-END, got #{opts[:lines].inspect}")
  end

  start, finish = range.split(/[-,]/)
  puts "## #{path} lines #{start}-#{finish}"
  puts
  out = git('log', '-L', "#{start},#{finish}:#{path}", '-s', '--date=short',
            '--format=%h%x09%ad%x09%an%x09%s', '-n', opts[:max].to_s)
  if out.strip.empty?
    puts '  git could not follow those lines. Either the range is outside the file, or the file was'
    puts '  renamed in a way `-L` cannot track. Try a narrower range.'
  else
    out.lines.reject { |l| l.strip.empty? }.each { |l| puts "  #{l.chomp}" }
    puts
    puts '  Every commit here changed those exact lines. The first one in the list is the most recent.'
  end
  puts
end
