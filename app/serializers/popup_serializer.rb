# A popup as the REST API shows it. `views` are { people:, views: } from PopupView.
class PopupSerializer
  def self.call(popup, views: { people: 0, views: 0 })
    {
      id: popup.id, title: popup.title, body_html: RichTextHtml.call(popup.body), footer_text: popup.footer_text,
      link_url: popup.link_url, link_label: popup.link_label, audience: popup.audience, roles: popup.roles.map(&:key).sort,
      frequency: popup.frequency, max_views: popup.max_views, starts_at: popup.starts_at, ends_at: popup.ends_at,
      active: popup.active?, state: popup.state, views: views, created_at: popup.created_at, updated_at: popup.updated_at
    }
  end
end
