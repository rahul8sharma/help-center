module ArticlesHelper
  REACTION_EMOJI = { "sad" => "😞", "neutral" => "😐", "happy" => "😃" }.freeze
  REACTION_LABELS = { "sad" => "No", "neutral" => "Somewhat", "happy" => "Yes" }.freeze

  def reaction_emoji(reaction) = REACTION_EMOJI.fetch(reaction.to_s)

  def reaction_label(reaction) = REACTION_LABELS.fetch(reaction.to_s)
end
