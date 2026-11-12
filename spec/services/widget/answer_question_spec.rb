require "rails_helper"

RSpec.describe Widget::AnswerQuestion do
  let(:project) { create(:project) }
  let(:conversation) { create(:conversation, project:, resolved_at: 1.hour.ago) }
  let(:suggest) { class_double(Widget::SuggestArticles, call: { body: Widget::SuggestArticles::FOUND, article_ids: [ 7 ] }) }
  let(:job) { class_double(AiAnswerJob, perform_later: nil) }

  def answer(**options) = described_class.call(conversation:, question: "  Where is   my booth? ", suggest:, job:, **options)

  shared_examples "records the question and reopens the conversation" do
    it "records the visitor's question and reopens the conversation", :aggregate_failures do
      result = answer
      expect(result).to be_a(described_class::Result)
      expect(result.question).to have_attributes(role: "visitor", body: "Where is my booth?", conversation:)
      expect(conversation.messages).to eq([ result.question, result.reply ])
      expect(conversation.reload.resolved_at).to be_nil
    end
  end

  context "without an AI agent" do
    include_examples "records the question and reopens the conversation"

    it "replies with article suggestions for the visitor's roles", :aggregate_failures do
      result = answer(roles: [ "exhibitor" ])

      expect(result.reply).to have_attributes(role: "bot", status: "done", body: Widget::SuggestArticles::FOUND, article_ids: [ 7 ])
      expect(suggest).to have_received(:call).with(project:, question: "Where is my booth?", roles: [ "exhibitor" ])
      expect(job).not_to have_received(:perform_later)
    end

    it "saves nothing when the suggestions can't be recorded", :aggregate_failures do
      allow(suggest).to receive(:call).and_raise(ActiveRecord::RecordInvalid)

      expect { answer }.to raise_error(ActiveRecord::RecordInvalid)
      expect(conversation.messages.reload).to be_empty
      expect(conversation.reload.resolved_at).to be_present
    end
  end

  context "with an AI agent that's switched off" do
    before { create(:ai_agent, project:, enabled: false) }

    it "still suggests articles" do
      expect(answer.reply).to be_bot
    end
  end

  context "with an AI agent that's on" do
    before { create(:ai_agent, project:) }

    include_examples "records the question and reopens the conversation"

    it "replies with a pending AI answer and queues the job with the verified user id", :aggregate_failures do
      result = answer(roles: [ "exhibitor" ], user_id: "42")

      expect(result.reply).to have_attributes(role: "ai", status: "pending", body: "")
      expect(job).to have_received(:perform_later).with(result.reply, user_id: "42", roles: [ "exhibitor" ])
      expect(suggest).not_to have_received(:call)
    end

    it "queues the job after the messages are saved" do
      allow(job).to receive(:perform_later) { |message| expect(message).to be_persisted }

      answer
    end
  end
end
