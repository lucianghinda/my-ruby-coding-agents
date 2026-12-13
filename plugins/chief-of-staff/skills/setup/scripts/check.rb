# frozen_string_literal: true

# Checks what the chief-of-staff plugin needs and installs nothing. Prints one
# line per item, ok or missing, with the command that fixes a missing item.
# Exits 0 when every required item is ok, 1 otherwise.
#
# Written for old Ruby too, so it can report one: checked on 2.6.

require "json"
require "open3"
require "rbconfig"

# One check result and how it prints.
class SetupLine
  attr_reader :status

  def initialize(status, item, detail, fix = nil)
    @status = status
    @item = item
    @detail = detail
    @fix = fix
  end

  # A missing item fails the check; unknown means the check could not tell.
  def blocking?
    status == "missing"
  end

  def to_s
    text = format("%<status>-8s %<item>-28s %<detail>s", status: @status, item: @item, detail: @detail)
    @fix ? "#{text}\n         fix: #{@fix}" : text
  end
end

# The checks, in the order they print.
class SetupCheck
  MINIMUM_RUBY = "3.4"
  CHECKLISTS = ["design-checklist.md", "rails-risk-checklists.md"].freeze
  MARKETPLACE = "my-ruby-coding-agents"
  INSTALL_RUBY = "install Ruby #{MINIMUM_RUBY} or newer " \
                 "(for example `brew install ruby`, or your version manager)".freeze

  def initialize(plugin:, project:, notes:, claude: "claude")
    @plugin = plugin
    @project = project
    @notes = notes.to_s
    @claude = claude
  end

  def lines
    [ruby, review_script] + CHECKLISTS.map { |name| checklist(name) } + [change_workflow]
  end

  private

  def ruby_ok?
    Gem::Version.new(RUBY_VERSION) >= Gem::Version.new(MINIMUM_RUBY)
  end

  def ruby
    detail = "Ruby #{RUBY_VERSION} at #{RbConfig.ruby}"
    return SetupLine.new("ok", "ruby #{MINIMUM_RUBY}+", detail) if ruby_ok?

    SetupLine.new("missing", "ruby #{MINIMUM_RUBY}+", "#{detail} is too old", INSTALL_RUBY)
  end

  def review_script
    script = File.join(@plugin, "skills/pr-review/scripts/review.rb")
    item = "review script"
    reinstall = "claude plugin install chief-of-staff@#{MARKETPLACE}"
    return SetupLine.new("missing", item, "#{script} not found", reinstall) unless File.file?(script)
    return SetupLine.new("missing", item, "needs Ruby #{MINIMUM_RUBY}+", INSTALL_RUBY) unless ruby_ok?

    _out, status = Open3.capture2e(RbConfig.ruby, script, "--help")
    return SetupLine.new("ok", item, "runs: ruby #{script}") if status.success?

    SetupLine.new("missing", item, "`ruby #{script} --help` failed", reinstall)
  end

  # The first place an agent finds the checklist: notes, project, plugin.
  def checklist(name)
    places = []
    places << ["notes folder", File.join(@notes, "context", name)] unless @notes.empty?
    places << ["project docs/", File.join(@project, "docs", name)]
    places << ["plugin copy", File.join(@plugin, "checklists", name)]
    found = places.find { |_label, path| File.file?(path) }
    return SetupLine.new("ok", name, "from the #{found[0]}: #{found[1]}") if found

    SetupLine.new("missing", name, "not in the notes folder, docs/ or the plugin",
                  "claude plugin install chief-of-staff@#{MARKETPLACE}")
  end

  # A dependency of chief-of-staff: installing the plugin installs and
  # enables it, so missing or disabled means something removed it.
  def change_workflow
    item = "change-workflow"
    fix = "claude plugin install change-workflow@#{MARKETPLACE}"
    plugins = installed_plugins
    return SetupLine.new("unknown", item, "could not run `#{@claude} plugin list --json`", fix) unless plugins

    entry = plugins.find { |plugin| plugin["id"].to_s.start_with?("change-workflow@") }
    return SetupLine.new("missing", item, "not installed", fix) unless entry
    if entry["enabled"] == false
      return SetupLine.new("missing", item, "#{entry["id"]} is disabled", "claude plugin enable #{entry["id"]}")
    end

    SetupLine.new("ok", item, "#{entry["id"]} installed and enabled")
  end

  def installed_plugins
    out, status = Open3.capture2(@claude, "plugin", "list", "--json")
    status.success? ? JSON.parse(out) : nil
  rescue SystemCallError, JSON::ParserError
    nil
  end
end

# The repository root, or the current folder outside a repository.
def project_root
  out, status = Open3.capture2("git", "rev-parse", "--show-toplevel", err: File::NULL)
  status.success? ? out.strip : Dir.pwd
rescue SystemCallError
  Dir.pwd
end

if $PROGRAM_NAME == __FILE__
  check = SetupCheck.new(plugin: File.expand_path("../../..", __dir__), project: project_root,
                         notes: ENV.fetch("NOTES_FOLDER", ""))
  lines = check.lines
  puts lines
  exit(lines.any?(&:blocking?) ? 1 : 0)
end
