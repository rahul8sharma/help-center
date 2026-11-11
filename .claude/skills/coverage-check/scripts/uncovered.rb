# Usage: ruby .claude/skills/coverage-check/scripts/uncovered.rb [COVERAGE_DIR=coverage] [path-substring ...]
# Prints line/branch coverage and what is uncovered for app files in the last SimpleCov run.
require "json"
dir = ARGV.first && File.directory?(ARGV.first) ? ARGV.shift : "coverage"
filters = ARGV
data = JSON.parse(File.read(File.join(dir, ".resultset.json"))).values.first["coverage"]
data.sort.each do |path, cov|
  next unless path.include?("/app/") || path.include?("/lib/")
  next if filters.any? && filters.none? { |f| path.include?(f) }
  lines = cov["lines"]
  relevant = lines.compact.size
  missed = lines.each_with_index.select { |c, _| c == 0 }.map { |_, i| i + 1 }
  branches = (cov["branches"] || {}).flat_map do |cond, outcomes|
    outcomes.map { |b, hits| [ cond, b, hits ] }
  end
  missed_branches = branches.select { |_, _, hits| hits.zero? }
  line_pct = relevant.zero? ? 100.0 : 100.0 * (relevant - missed.size) / relevant
  branch_pct = branches.empty? ? 100.0 : 100.0 * (branches.size - missed_branches.size) / branches.size
  next if filters.empty? && missed.empty? && missed_branches.empty?
  puts format("%-75s line %5.1f%%  branch %5.1f%%", path.sub(/.*\/(app|lib)\//, '\1/'), line_pct, branch_pct)
  puts "    missed lines: #{missed.join(', ')}" if missed.any?
  missed_branches.each { |cond, b, _| puts "    missed branch: #{b} (condition #{cond})" }
end
