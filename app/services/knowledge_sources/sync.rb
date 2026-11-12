module KnowledgeSources
  # Replaces a source's chunks with the docs now on its branch: Markdown and text files whose
  # paths match the source's `paths` (never code), within the size limits. Records the outcome
  # on the source (ready, or failed with the reason).
  class Sync < ApplicationService
    EXTENSIONS = %w[.md .mdx .markdown .txt .rst].freeze
    MAX_FILE_BYTES = 200.kilobytes
    MAX_FILES = 300
    MAX_CHUNKS = 2_000

    def initialize(source:, archive: GithubArchive.new(source), now: Time.current)
      @source = source
      @archive = archive
      @now = now
    end

    def call
      @source.update_columns(status: "syncing", last_error: nil, updated_at: @now)
      rows = chunk_rows
      KnowledgeSource.transaction do
        KnowledgeChunk.where(knowledge_source: @source).delete_all
        KnowledgeChunk.insert_all!(rows) if rows.any?
        @source.update_columns(status: "ready", chunks_count: rows.size, last_synced_at: @now, updated_at: @now)
      end
    rescue GithubArchive::Error => e
      @source.update_columns(status: "failed", last_error: e.message, updated_at: @now)
    end

    private

    def chunk_rows
      rows = []
      files = 0
      @archive.each_file do |path, file|
        next unless doc?(path) && file.header.size <= MAX_FILE_BYTES && (files += 1) <= MAX_FILES

        text = file.read.to_s.force_encoding(Encoding::UTF_8).scrub("")
        SplitDocument.call(path:, text:).each do |heading, content|
          rows << row(path, heading, content, rows.size) if rows.size < MAX_CHUNKS
        end
      end
      rows
    end

    def doc?(path)
      EXTENSIONS.include?(File.extname(path).downcase) && @source.paths.any? { |pattern| matches?(pattern, path) }
    end

    # "docs/**" means everything under docs/, at any depth.
    def matches?(pattern, path)
      pattern = "#{pattern}/*" if pattern.end_with?("**")
      File.fnmatch?(pattern, path, File::FNM_PATHNAME | File::FNM_EXTGLOB | File::FNM_CASEFOLD)
    end

    def row(path, heading, content, position)
      { knowledge_source_id: @source.id, project_id: @source.project_id, path:, heading:, content:, position:, created_at: @now }
    end
  end
end
