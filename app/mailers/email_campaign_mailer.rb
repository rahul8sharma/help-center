# EmailCampaign emails. `campaign` is the real one to a contact (an EmailDelivery), with an
# open-tracking image, tracked links and an unsubscribe link and header. `preview` is a copy
# with a sample or chosen contact's details, for the staff preview and test sends: nothing is
# tracked and its unsubscribe link goes nowhere.
class EmailCampaignMailer < ApplicationMailer
  helper ApplicationHelper
  layout "campaign_email"

  def campaign
    @delivery = params.fetch(:delivery)
    @campaign = @delivery.email_campaign
    @unsubscribe_url = email_unsubscribe_url(token: @delivery.token)
    @open_url = email_open_url(format: :gif, token: @delivery.token)
    # One-click unsubscribe (RFC 8058), which Gmail and Yahoo ask of bulk senders.
    headers["List-Unsubscribe"] = "<#{@unsubscribe_url}>"
    headers["List-Unsubscribe-Post"] = "List-Unsubscribe=One-Click"
    contact = @delivery.contact || Contact.new(name: @delivery.name, email: @delivery.email, external_id: "")
    compose(contact, to: email_address_with_name(@delivery.email, @delivery.name))
  end

  # params: campaign:, to:, test: true to mark the subject "[Test]", and the contact to fill in the variables:
  # `contact:` when built now (the staff preview), or `contact_id:` (blank for Contact.sample) when queued, as
  # a job can only carry saved records.
  def preview
    @campaign = params.fetch(:campaign)
    @unsubscribe_url = "#"
    contact = params[:contact] || EmailPreview.contact_for(@campaign.project, params[:contact_id])
    compose(contact, to: params.fetch(:to), subject_prefix: params[:test] ? "[Test] " : "")
  end

  private

  def compose(contact, to:, subject_prefix: "")
    @project = @campaign.project
    variables = EmailVariables.new(contact:, project: @project)
    @preheader = variables.text(@campaign.preheader)
    @subject = variables.text(@campaign.subject)
    @body_html = prepare_links(variables.html(@campaign.body.to_s))
    @body_text = variables.text(@campaign.body.to_plain_text)
    mail(
      to: to, subject: "#{subject_prefix}#{@subject}",
      from: email_address_with_name(Mail::Address.new(self.class.default[:from]).address, @campaign.sender_name),
      reply_to: @campaign.reply_to_address
    ) do |format|
      format.html { render "campaign" }
      format.text { render "campaign", layout: false }
    end
  end

  # Action Text keeps only safe links, but a variable can make a whole href (href="{{name}}"), so any
  # link that isn't web or mailto after filling in loses its href. Web links in a sent email go through
  # the click counter (EmailDeliveries::ClicksController), signed so it only redirects to this email's links.
  def prepare_links(html)
    fragment = Nokogiri::HTML5.fragment(html)
    fragment.css("a[href]").each do |link|
      href = link["href"].strip
      if !href.match?(%r{\A(https?://|mailto:)}i)
        link.remove_attribute("href")
      elsif @delivery && href.match?(%r{\Ahttps?://}i)
        link["href"] = email_click_url(token: @delivery.token, url: EmailDelivery.link_verifier.generate(href, purpose: @delivery.link_purpose))
      end
    end
    fragment.to_html
  end
end
