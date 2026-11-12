# A GitHub repository whose docs the AI agent may quote to every visitor. Syncing
# (KnowledgeSources::Sync) keeps only Markdown and text files under `paths`, never code,
# split into searchable KnowledgeChunks. Read only: it downloads and never pushes.
class KnowledgeSource < ApplicationRecord
  include Audited

  # owner/name, neither of them "." or "..".
  REPOSITORY = %r{\A(?!\.{1,2}/)[A-Za-z0-9_.-]+/(?!\.{1,2}\z)[A-Za-z0-9_.-]+\z}

  belongs_to :project
  has_many :chunks, class_name: "KnowledgeChunk", dependent: :delete_all

  encrypts :access_token
  enum :status, { pending: "pending", syncing: "syncing", ready: "ready", failed: "failed" }, validate: true

  # Takes a pasted GitHub URL too: https://github.com/owner/name(.git).
  normalizes :repository, with: ->(repo) { repo.strip.delete_prefix("https://").delete_prefix("github.com/").delete_suffix("/").delete_suffix(".git") }
  normalizes :name, :branch, with: ->(value) { value.strip }
  normalizes :paths, with: ->(paths) { Array(paths).map { |path| path.to_s.strip.delete_prefix("/") }.compact_blank.uniq }
  normalizes :access_token, with: ->(token) { token.strip.presence }

  validates :name, presence: true, length: { maximum: 100 }
  validates :repository, format: { with: REPOSITORY, message: "must be owner/name, like rails/rails" },
                         uniqueness: { scope: %i[project_id branch], message: "and branch are already a source" }
  validates :branch, format: { with: %r{\A[\w.\-/]+\z}, message: "must be a branch name" }
  validates :paths, presence: true

  scope :ordered, -> { order(:name, :id) }

  def url = "https://github.com/#{repository}"

  def file_url(path) = "#{url}/blob/#{branch}/#{path}"

  # Text-area friendly paths, one per line.
  def paths_text = paths.join("\n")

  def paths_text=(text)
    self.paths = text.to_s.split(/[\n,]+/)
  end
end
