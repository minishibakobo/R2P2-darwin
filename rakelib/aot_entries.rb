# Prints the `Module.method` entries of the kernel file named by ARGV[0]: every
# `def self.` of its top-level modules, one a line. Run by aot.rake with CRuby.
require "prism"

result = Prism.parse_file(ARGV.fetch(0))
abort result.errors.map(&:message).join("\n") unless result.success?
result.value.statements.body.grep(Prism::ModuleNode).each do |mod|
  defs = mod.body ? mod.body.body.grep(Prism::DefNode).select { |d| d.receiver.is_a?(Prism::SelfNode) } : []
  defs.each { |d| puts "#{mod.name}.#{d.name}" }
end
