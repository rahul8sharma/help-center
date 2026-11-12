module KnowledgeSources
  # Splits a Markdown or text document into sections under their headings, each at most
  # MAX_LENGTH characters (longer ones are cut between paragraphs). Returns [heading, text] pairs.
  class SplitDocument < ApplicationService
    MAX_LENGTH = 1_500
    HEADING = /\A\#{1,4}\s+(.+?)\s*#*\s*\z/

    def initialize(path:, text:)
      @path = path
      @text = text
    end

    def call
      sections.flat_map do |heading, lines|
        pieces(lines.join("\n").strip).map { |piece| [ heading, piece ] }
      end
    end

    private

    def sections
      title = File.basename(@path)
      @text.each_line(chomp: true).each_with_object([ [ title, [] ] ]) do |line, sections|
        if (heading = line[HEADING, 1])
          sections << [ heading.truncate(200), [] ]
        else
          sections.last.last << line
        end
      end
    end

    def pieces(text)
      return [] if text.empty?

      text.split(/\n{2,}/).map { |paragraph| paragraph.first(MAX_LENGTH) }.each_with_object([ +"" ]) do |paragraph, pieces|
        if pieces.last.empty? then pieces.last << paragraph
        elsif pieces.last.length + 2 + paragraph.length > MAX_LENGTH then pieces << paragraph.dup
        else pieces.last << "\n\n" << paragraph
        end
      end
    end
  end
end
