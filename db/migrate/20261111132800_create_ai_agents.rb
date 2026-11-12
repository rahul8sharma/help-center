class CreateAiAgents < ActiveRecord::Migration[8.1]
  def change
    # One per project: the AI that answers on the widget's Ask AI tab, through any
    # OpenAI-compatible chat API (Ollama on this machine for the demo).
    create_table :ai_agents do |t|
      t.references :project, null: false, foreign_key: true, index: { unique: true }
      t.boolean :enabled, null: false, default: false
      t.string :name, null: false
      t.string :endpoint_url, null: false
      t.string :model, null: false
      t.string :api_key
      t.string :tone, null: false, default: "friendly"
      t.text :guidance, null: false, default: ""
      t.boolean :use_articles, null: false, default: true

      t.timestamps
    end
    add_check_constraint :ai_agents, "tone IN ('friendly', 'neutral', 'professional')", name: "ai_agents_tone_check"
  end
end
