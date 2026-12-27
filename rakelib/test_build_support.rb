require "minitest/autorun"
require "tmpdir"
require "fileutils"
require "open3"
require "rake"

BUILD_DIR    = "/build"
ROOT         = File.expand_path("..", __dir__)
PICORUBY_SRC = File.join(ROOT, "vendor", "picoruby")
require_relative "build_support"

class TestMrubyEnv < Minitest::Test
  def setup
    @saved = ENV["R2P2_RUBY_PREFIX"]
    @prefix = Dir.mktmpdir("test_build_support")
  end

  def teardown
    ENV["R2P2_RUBY_PREFIX"] = @saved
    FileUtils.rm_rf(@prefix)
  end

  def test_the_ruby_on_path_builds_mruby_by_default
    ENV.delete("R2P2_RUBY_PREFIX")
    refute_includes mruby_env("config.rb"), "PATH"
  end

  def test_the_prefix_comes_first_on_path
    FileUtils.mkdir_p(File.join(@prefix, "bin"))
    FileUtils.touch(File.join(@prefix, "bin", "rake"))
    ENV["R2P2_RUBY_PREFIX"] = @prefix
    assert_equal "#{@prefix}/bin:#{ENV["PATH"]}", mruby_env("config.rb")["PATH"]
  end

  def test_a_prefix_without_rake_stops_the_build
    ENV["R2P2_RUBY_PREFIX"] = @prefix
    error = assert_raises(RuntimeError) { mruby_env("config.rb") }
    assert_includes error.message, @prefix
  end
end

class TestFetchPinnedGems < Minitest::Test
  include Rake::DSL

  def setup
    @tmp = Dir.mktmpdir("test_build_support")
    @origin = File.join(@tmp, "origin", "picorake")
    @clone = File.join(@tmp, "build", "repos", "ios", "picorake")
    FileUtils.mkdir_p(@origin)
    git(@origin, "init", "--quiet")
    @old = commit("one")
    git(@tmp, "clone", "--quiet", @origin, @clone)
    @config = File.join(@tmp, "config.rb")
  end

  def teardown
    FileUtils.rm_rf(@tmp)
  end

  def git(dir, *args)
    output, status = Open3.capture2e("git", "-C", dir, "-c", "user.name=t", "-c", "user.email=t@example.com", *args)
    assert status.success?, output
    output.strip
  end

  def commit(message)
    git(@origin, "commit", "--quiet", "--allow-empty", "-m", message)
    git(@origin, "rev-parse", "HEAD")
  end

  def fetch(commit)
    File.write(@config, <<~RUBY)
      conf.gem github: "someone/unpinned"
      conf.gem github: "minishibakobo/picorake", path: "mrbgems/picorake-cli",
               checksum_hash: "#{commit}"
    RUBY
    capture_io { fetch_pinned_gems("MRUBY_BUILD_DIR" => File.join(@tmp, "build"), "MRUBY_CONFIG" => @config) }
  end

  def test_a_raised_pin_reaches_a_clone_of_an_earlier_build
    raised = commit("two")
    fetch(raised)
    assert_equal "commit", git(@clone, "cat-file", "-t", raised)
  end

  def test_a_clone_that_has_the_commit_needs_no_network
    FileUtils.rm_rf(@origin)
    fetch(@old)
    assert_equal @old, git(@clone, "rev-parse", "HEAD")
  end
end
