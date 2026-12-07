# Turns the JSON of `texlogsieve --json` (stdin) into GitHub annotations and a job summary.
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

rows = messages.map do |m|
  file = repo_path(m['file'], workspace)
  line = m['line']
  text = m['message'].strip
  properties = ["title=#{escape_property("LaTeX #{m['level']} (#{root_file})")}"]
  properties << "file=#{escape_property(file)}" if file
  properties << "line=#{line}" if file && line
  puts "::#{m['level']} #{properties.join(',')}::#{escape_data(text)}"
  { level: m['level'], location: [file || m['file'], line].compact.join(':'), text: text }
end

errors = rows.count { |r| r[:level] == 'error' }
warnings = rows.size - errors

summary_path = ENV['GITHUB_STEP_SUMMARY']
if summary_path && !summary_path.empty?
  File.open(summary_path, 'a') do |summary|
    summary.puts "### `#{root_file}`: #{errors} error(s), #{warnings} warning(s)", ''
    if markdown_log && File.file?(markdown_log)
      summary.puts '<details><summary>Log digest by ltx2any</summary>', '', File.read(markdown_log), '', '</details>', ''
    elsif rows.any?
      summary.puts '| | Location | Message |', '|---|---|---|'
      rows.each do |r|
        icon = r[:level] == 'error' ? ':x:' : ':warning:'
        text = r[:text].gsub('|', '\|').gsub("\n", '<br>')
        summary.puts "| #{icon} | `#{r[:location]}` | #{text} |"
      end
      summary.puts ''
    end
  end
end

exit(errors.positive? ? 3 : 0)
