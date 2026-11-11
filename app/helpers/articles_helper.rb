module ArticlesHelper
  REACTION_EMOJI = { "sad" => "😞", "neutral" => "😐", "happy" => "😃" }.freeze
  REACTION_LABELS = { "sad" => "No", "neutral" => "Somewhat", "happy" => "Yes" }.freeze

  # Search results carry a ts_headline snippet with matches between ⟦ and ⟧.
  # Splitting on the markers lets safe_join escape every piece, so the only
  # HTML that gets through is our <mark>. Odd pieces are the matches.
  def search_snippet(article)
    snippet = article.attributes["snippet"]
    return article.summary if snippet.blank?

    safe_join(snippet.split(/[⟦⟧]/).each_with_index.map { |piece, index| index.odd? ? tag.mark(piece) : piece })
  end

  def reaction_emoji(reaction) = REACTION_EMOJI.fetch(reaction.to_s)

  def reaction_label(reaction) = REACTION_LABELS.fetch(reaction.to_s)
end
