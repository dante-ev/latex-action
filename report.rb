# Turns the JSON of `texlogsieve --json` (stdin) into GitHub annotations (plus ltx2any's digest in the job summary).
# Usage: report.rb ROOT_FILE [MARKDOWN_LOG]
# Exits 3 if the log contains errors, so callers can fail compilers that do not.

require 'json'

root_file, markdown_log = ARGV

begin
  messages = JSON.parse($stdin.read)
rescue JSON::ParserError
  warn "Could not parse the LaTeX log of #{root_file}; no annotations."
  exit 0
end
# texlogsieve's levels above warning (critical, unknown) are no errors: those are flagged as "error".
messages = messages.map { |m| m.merge('level' => m['severity'] == 'error' ? 'error' : 'warning') }

workspace = ENV['GITHUB_WORKSPACE']

# LaTeX reports paths relative to the compile directory; annotations need them relative to the repository.
def repo_path(source, workspace)
  return nil if source.nil? || source.empty?
  return source.delete_prefix('./') if workspace.nil?

  path = File.expand_path(source)
  path.start_with?("#{workspace}/") ? path.delete_prefix("#{workspace}/") : nil
end

def escape_data(text)
  text.gsub('%', '%25').gsub("\r", '%0D').gsub("\n", '%0A')
end

def escape_property(text)
  escape_data(text).gsub(':', '%3A').gsub(',', '%2C')
end

messages.each do |m|
  file = repo_path(m['file'], workspace)
  properties = ["title=#{escape_property("LaTeX #{m['level']} (#{root_file})")}"]
  properties << "file=#{escape_property(file)}" if file
  properties << "line=#{m['line']}" if file && m['line']
  puts "::#{m['level']} #{properties.join(',')}::#{escape_data(m['message'].strip)}"
end

# Annotations already carry every message; only ltx2any's rendered digest adds to that.
summary_path = ENV['GITHUB_STEP_SUMMARY']
if summary_path && !summary_path.empty? && markdown_log && File.file?(markdown_log)
  File.open(summary_path, 'a') do |summary|
    summary.puts "<details><summary>Log digest of <code>#{root_file}</code> by ltx2any</summary>", '', File.read(markdown_log), '', '</details>', ''
  end
end

exit(messages.any? { |m| m['level'] == 'error' } ? 3 : 0)
