# frozen_string_literal: true

require "test_helper"
require "json"
require "open3"
require "tmpdir"

# Drives the handoff hook through a compaction: save before, load back after.
class TestHandoffHook < Minitest::Test
  SCRIPT = File.expand_path("../../plugins/change-workflow/scripts/handoff_hook.rb", __dir__)

  def setup
    @root = Dir.mktmpdir
    @repo = File.join(@root, "shop")
    @notes = File.join(@root, "notes")
    Dir.mkdir(@repo)
    git("init", "-q", "-b", "lg/stripe-retry")
    git("-c", "user.name=T", "-c", "user.email=t@example.com", "commit", "--allow-empty", "-qm", "start")
    File.write(File.join(@repo, "app.rb"), "puts 1\n")
  end

  def teardown
    FileUtils.rm_rf(@root)
  end

  def test_pre_compact_saves_what_git_knows_and_marks_the_rest_to_fill
    hook("pre_compact", "session_id" => "s1", "trigger" => "auto")
    file = Dir[File.join(@notes, "handoffs", "*-stripe-retry-compact-s1.md")].first
    text = File.read(file)
    assert_match(/^repo: shop$/, text)
    assert_match(%r{^branch: lg/stripe-retry$}, text)
    assert_match(/^restored: false$/, text)
    assert_includes text, "## Modified Files\n- app.rb\n"
    assert_includes text, "## Next Steps\n<!-- to fill from the conversation -->"
    assert File.directory?(File.join(@notes, "handoffs", "_archive"))
  end

  def test_a_second_compaction_keeps_the_filled_sections_and_refreshes_the_files
    hook("pre_compact", "session_id" => "s1")
    file = Dir[File.join(@notes, "handoffs", "*.md")].first
    File.write(file, File.read(file).sub("## Goal\n<!-- to fill from the conversation -->", "## Goal\nRetry webhooks"))
    File.write(File.join(@repo, "retry.rb"), "")
    hook("pre_compact", "session_id" => "s1")
    text = File.read(file)
    assert_includes text, "## Goal\nRetry webhooks"
    assert_includes text, "## Modified Files\n- app.rb\n- retry.rb\n\n## Failed Approaches"
  end

  def test_two_sessions_on_one_branch_get_their_own_files
    hook("pre_compact", "session_id" => "s1")
    hook("pre_compact", "session_id" => "s2")
    assert_equal 2, Dir[File.join(@notes, "handoffs", "*-stripe-retry-compact-*.md")].size
  end

  def test_session_start_after_compaction_loads_this_sessions_handoff
    hook("pre_compact", "session_id" => "s1")
    out = hook("session_start", "session_id" => "s1", "source" => "compact")
    assert_includes out, "Before compaction the hook saved"
    assert_includes out, "branch: lg/stripe-retry"
  end

  def test_a_restored_handoff_is_not_loaded_again
    hook("pre_compact", "session_id" => "s1")
    file = Dir[File.join(@notes, "handoffs", "*.md")].first
    File.write(file, File.read(file).sub("restored: false", "restored: true"))
    assert_equal "", hook("session_start", "session_id" => "s1").strip
  end

  def test_without_notes_folder_nothing_is_written_and_the_model_is_told
    hook("pre_compact", { "session_id" => "s1" }, notes: nil)
    refute File.exist?(@notes)
    assert_includes hook("session_start", { "session_id" => "s1" }, notes: nil), "NOTES_FOLDER is not set"
  end

  def test_outside_git_the_topic_is_the_folder_name_and_bad_input_never_fails
    plain = File.join(@root, "Plain Folder")
    Dir.mkdir(plain)
    hook("pre_compact", "cwd" => plain)
    assert_equal 1, Dir[File.join(@notes, "handoffs", "*-plain-folder-compact-*.md")].size
    _out, status = Open3.capture2e({ "NOTES_FOLDER" => @notes }, RbConfig.ruby, SCRIPT, "pre_compact",
                                   stdin_data: "{not json")
    assert status.success?
  end

  def test_agy_session_start_emits_protojson_inject_steps
    hook("pre_compact", "conversationId" => "conv1234")
    parsed = JSON.parse(hook("session_start", "hookEventName" => "SessionStart", "conversationId" => "conv1234"))
    assert_includes parsed.dig("injectSteps", 0, "systemMessage", "systemMessage"), "branch: lg/stripe-retry"
  end

  private

  def hook(event, input = {}, notes: @notes, **fields)
    payload = { "cwd" => @repo }.merge(input).merge(fields)
    out, status = Open3.capture2e({ "NOTES_FOLDER" => notes }, RbConfig.ruby, SCRIPT, event,
                                  stdin_data: JSON.generate(payload))
    assert status.success?, out
    out
  end

  def git(*args)
    out, status = Open3.capture2e("git", "-C", @repo, *args)
    assert status.success?, out
    out
  end
end
