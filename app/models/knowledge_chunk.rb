# One section (under a heading) of a doc synced from a KnowledgeSource.
class KnowledgeChunk < ApplicationRecord
  belongs_to :knowledge_source
  belongs_to :project

  def file_url = knowledge_source.file_url(path)
end
