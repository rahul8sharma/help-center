module Ai
  # Writes a pending AI answer (Message) as the model streams it: the widget sees the text grow
  # (Turbo Stream updates, at most every BROADCAST_EVERY seconds), then refreshes to the finished
  # answer with its sources. If the model can't be reached or says nothing, it falls back to
  # article suggestions (SuggestArticles), marked failed for the Answers log.
  class ReplyToMessage < ApplicationService
    BROADCAST_EVERY = 0.25
    HISTORY = 6

    def initialize(message:, user_id: nil, roles: [], answer: Answer, suggest: Widget::SuggestArticles, recorder: SearchQueries::Record,
                   clock: -> { Process.clock_gettime(Process::CLOCK_MONOTONIC) })
      @message = message
      @user_id = user_id
      @roles = roles
      @answer = answer
      @suggest = suggest
      @recorder = recorder
      @clock = clock
      @text = +""
      @broadcast_at = 0
    end

    def call
      return unless @message.pending?

      @message.update!(status: :streaming)
      result = @answer.call(agent: project.ai_agent, question:, history:, user_id: @user_id, roles: @roles) { |delta| show_progress(delta) }
      result.text.present? ? finish(result) : fall_back
    rescue Client::Error => e
      Rails.logger.warn("AI answer #{@message.id} failed: #{e.message}")
      fall_back
    ensure
      Turbo::StreamsChannel.broadcast_refresh_to(*answers_stream)
    end

    private

    def conversation = @message.conversation

    def project = conversation.project

    # The visitor's Ask AI page listens before their conversation exists (AiAgent.stream_for).
    def answers_stream = AiAgent.stream_for(project, conversation.viewer)

    def earlier = @earlier ||= conversation.messages.where(id: ...@message.id).to_a

    def question = earlier.reverse.find(&:visitor?)&.body.to_s

    # The turns before the question, oldest first, as chat messages.
    def history
      earlier[0...-1].last(HISTORY).filter_map do |message|
        next if message.body.blank?

        { role: message.visitor? ? "user" : "assistant", content: message.body }
      end
    end

    def show_progress(delta)
      @text << delta
      now = @clock.call
      return if now - @broadcast_at < BROADCAST_EVERY

      @broadcast_at = now
      Turbo::StreamsChannel.broadcast_update_to(*answers_stream, target: ActionView::RecordIdentifier.dom_id(@message, :body),
                                                                   html: ERB::Util.html_escape(@text))
    end

    def finish(result)
      @message.update!(status: :done, body: result.text.first(4_000), article_ids: result.articles.map(&:id), sources: {
        "docs" => result.chunks.map { |chunk| { "path" => chunk.path, "heading" => chunk.heading, "url" => chunk.file_url } }.uniq,
        "lookups" => result.lookups.map { |lookup| lookup.query.name }
      })
      @recorder.call(project:, query: question, results_count: result.articles.size + result.chunks.size)
    end

    def fall_back
      @message.update!(status: :failed, **@suggest.call(project:, question:, roles: @roles))
    end
  end
end
