require "rails_helper"

RSpec.describe "AI agent connection test" do
  let(:project) { create(:project) }
  let(:client) { instance_double(Ai::Client) }

  before do
    create(:ai_agent, project:, model: "phi4-mini")
    allow(Ai::Client).to receive(:new).and_return(client)
  end

  def test_connection
    post project_ai_agent_connection_test_path(project)
    expect(response).to redirect_to(project_ai_agent_path(project))
  end

  it "says the model is ready, with or without the :latest tag", :aggregate_failures do
    allow(client).to receive(:models).and_return([ "phi4-mini" ], [ "llama3", "phi4-mini:latest" ])

    2.times do
      test_connection
      expect(flash[:notice]).to eq("Connected: phi4-mini is ready.")
    end
  end

  it "says how to get a missing model" do
    allow(client).to receive(:models).and_return([ "llama3" ])
    test_connection

    expect(flash[:alert]).to eq("Connected, but the server doesn't have phi4-mini. With Ollama, run: ollama pull phi4-mini")
  end

  it "says why the server couldn't be reached" do
    allow(client).to receive(:models).and_raise(Ai::Client::Error, "Couldn't reach the model server.")
    test_connection

    expect(flash[:alert]).to eq("Couldn't reach the model server.")
  end
end
