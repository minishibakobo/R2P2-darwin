# The entries aot.rake reads from a kernel file. Run: ruby rakelib/test_aot_entries.rb
require "minitest/autorun"
require "open3"
require "rbconfig"
require "tempfile"

class AotEntriesTest < Minitest::Test
  def entries(source)
    Tempfile.create(["kernel", ".rb"]) do |f|
      f.write(source)
      f.flush
      Open3.capture3(RbConfig.ruby, File.join(__dir__, "aot_entries.rb"), f.path)
    end
  end

  def test_names_every_singleton_method_of_the_top_level_modules
    out, _err, status = entries("module A\n  def self.x(n) = n\n  def y; end\n  def self.z; end\nend\nmodule Empty; end\nmodule B; def self.w; end; end\ndef self.top; end\n")
    assert status.success?
    assert_equal "A.x\nA.z\nB.w\n", out
  end

  def test_fails_on_a_file_that_does_not_parse
    out, err, status = entries("module A\n  def self.x(\nend\n")
    refute status.success?
    assert_empty out
    refute_empty err
  end
end
