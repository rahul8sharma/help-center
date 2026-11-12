require "rails_helper"

RSpec.describe Ai::ReplyToMessage do
  include ActionCable::TestHelper

  let(:project) { create(:project) }
  let!(:agent) { create(:ai_agent, project:) }
  let(:conversation) { create(:conversation, project:) }
  let(:article) { create(:article, :published, project:) }
  let(:chunk) { create(:knowledge_chunk, knowledge_source: create(:knowledge_source, project:, repository: "acme/docs", branch: "main")) }
  let(:lookup) { Ai::Answer::Lookup.new(query: build(:data_query, name: "My booth"), rows: [], error: nil) }
  let(:answer) { class_double(Ai::Answer) }
  let(:suggest) { class_double(Widget::SuggestArticles, call: { body: Widget::SuggestArticles::NOT_FOUND, article_ids: [] }) }
  let(:recorder) { class_double(SearchQueries::Record, call: nil) }
  let(:stream) { [ project.to_gid_param, "ai_answers", conversation.viewer ].join(":") }
  let!(:message) do
    create(:message, conversation:, body: "Hi")
    create(:message, :ai, conversation:, body: "Hello! How can I help?")
    create(:message, :pending, conversation:) # stalled, so blank: left out of the history
    create(:message, conversation:, body: "Where is my booth?")
    create(:message, :pending, conversation:)
  end

  def reply(**options) = described_class.call(message:, user_id: "42", roles: [ "exhibitor" ], answer:, suggest:, recorder:, **options)

  def answers(*pieces, articles: [ article ], chunks: [ chunk ], lookups: [ lookup ])
    allow(answer).to receive(:call) do |**, &block|
      pieces.each { |piece| block.call(piece) }
      Ai::Answer::Result.new(text: pieces.join.strip, articles:, chunks:, lookups:)
    end
  end

  it "answers the visitor's question with the conversation so far, for their verified id and roles" do
    answers("B12.")
    reply

    expect(answer).to have_received(:call).with(agent:, question: "Where is my booth?", user_id: "42", roles: [ "exhibitor" ],
                                                history: [ { role: "user", content: "Hi" }, { role: "assistant", content: "Hello! How can I help?" } ])
  end

  it "saves the finished answer with what it drew on, and logs the question", :aggregate_failures do
    answers("Your booth ", "is **B12**. ")
    reply

    expect(message.reload).to have_attributes(status: "done", body: "Your booth is **B12**.", article_ids: [ article.id ], sources: {
      "docs" => [ { "path" => chunk.path, "heading" => chunk.heading, "url" => "https://github.com/acme/docs/blob/main/#{chunk.path}" } ],
      "lookups" => [ "My booth" ]
    })
    expect(recorder).to have_received(:call).with(project:, query: "Where is my booth?", results_count: 2)
  end

  it "streams the text as it grows, at most every BROADCAST_EVERY seconds, then refreshes the page", :aggregate_failures do
    times = [ 10.0, 10.1, 10.4 ]
    answers("Your ", "booth ", "<is> B12.")

    reply(clock: -> { times.shift })

    broadcasts = broadcasts(stream).map { |broadcast| JSON.parse(broadcast) }
    expect(broadcasts.size).to eq(3)
    expect(broadcasts[0]).to include(%(action="update"), %(target="#{ActionView::RecordIdentifier.dom_id(message, :body)}"), "Your ")
    expect(broadcasts[1]).to include("Your booth &lt;is&gt; B12.")
    expect(broadcasts[2]).to include(%(action="refresh"))
  end

  it "falls back to article suggestions when the model says nothing", :aggregate_failures do
    answers(" ")
    reply

    expect(message.reload).to have_attributes(role: "ai", status: "failed", body: Widget::SuggestArticles::NOT_FOUND, article_ids: [])
    expect(suggest).to have_received(:call).with(project:, question: "Where is my booth?", roles: [ "exhibitor" ])
    expect(recorder).not_to have_received(:call)
  end

  it "falls back, and still refreshes the page, when the model can't be reached", :aggregate_failures do
    allow(answer).to receive(:call).and_raise(Ai::Client::Error, "down")
    allow(Rails.logger).to receive(:warn)

    reply

    expect(message.reload).to be_failed
    expect(Rails.logger).to have_received(:warn).with("AI answer #{message.id} failed: down")
    expect(JSON.parse(broadcasts(stream).sole)).to include(%(action="refresh"))
  end

  it "does nothing for an answer that's no longer pending", :aggregate_failures do
    message.update!(status: :done, body: "Already answered")
    allow(answer).to receive(:call)

    reply

    expect(answer).not_to have_received(:call)
    expect(message.reload.body).to eq("Already answered")
  end

  it "asks an empty question when the visitor's message is gone" do
    lone = create(:message, :pending)
    answers("Hello")

    described_class.call(message: lone, answer:, suggest:, recorder:)

    expect(answer).to have_received(:call).with(hash_including(question: "", history: []))
  end

  it "uses the real collaborators by default" do
    allow(Ai::Answer).to receive(:call).and_return(Ai::Answer::Result.new(text: "Hi", articles: [], chunks: [], lookups: []))

    described_class.call(message:)

    expect(message.reload).to have_attributes(status: "done", body: "Hi")
  end
end
