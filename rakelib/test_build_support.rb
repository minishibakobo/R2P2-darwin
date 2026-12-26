require "minitest/autorun"
require "tmpdir"
require "fileutils"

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
