module ChatHelper
  # Web addresses in a chat message; trailing punctuation stays text.
  URL = %r{(https?://[^\s<>"]*[^\s<>".,;:!?)\]'])}i

  # A chat message as written: escaped, with web addresses as links that open in a new tab.
  # Keep `whitespace-pre-line` on the element so line breaks show.
  def chat_text(body)
    safe_join(body.to_s.split(URL).map.with_index do |part, index|
      index.odd? ? link_to(part, part, target: "_blank", rel: "noopener noreferrer nofollow", class: "underline underline-offset-2") : part
    end)
  end

  # "now", "5m", "3h", "2d", then the date: the Inbox list's times.
  def short_time_ago(time, now = Time.current)
    seconds = now - time
    if seconds < 60 then "now"
    elsif seconds < 3_600 then "#{(seconds / 60).floor}m"
    elsif seconds < 86_400 then "#{(seconds / 3_600).floor}h"
    elsif seconds < 7 * 86_400 then "#{(seconds / 86_400).floor}d"
    else l(time.to_date, format: :short)
    end
  end
end
