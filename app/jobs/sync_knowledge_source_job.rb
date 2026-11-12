class SyncKnowledgeSourceJob < ApplicationJob
  queue_as :default
  discard_on ActiveJob::DeserializationError # the source was deleted

  def perform(source)
    KnowledgeSources::Sync.call(source:)
    source.broadcast_refresh_to(source.project, :ai_agent)
  end
end
