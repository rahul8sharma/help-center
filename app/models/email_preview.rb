# An email as one contact will get it, for the staff preview: built by the mailer exactly as
# it sends (EmailCampaignMailer#preview), with how many contacts it would go to.
class EmailPreview
  # Contacts staff can preview as, besides the sample.
  CONTACT_CHOICES = 20

  attr_reader :campaign, :contact

  def self.contact_choices(project) = project.contacts.emailable.recently_seen.limit(CONTACT_CHOICES)

  # The chosen contact of the project, else Contact.sample.
  def self.contact_for(project, id) = (project.contacts.find_by(id: id) if id.present?) || Contact.sample(project)

  def initialize(campaign:, contact:)
    @campaign = campaign
    @contact = contact
  end

  def html = message.html_part.decoded

  def subject = message.subject

  def preheader = EmailVariables.new(contact:, project: campaign.project).text(campaign.preheader)

  def from_address = message.from.first

  def to = contact.email

  # Names in {{ }} that aren't variables, from the subject, preheader and body.
  def unknown_variables = [ campaign.subject, campaign.preheader, campaign.body.body&.to_html ].flat_map { |text| EmailVariables.unknown_in(text) }.uniq

  def recipient_count = @recipient_count ||= campaign.recipients.count

  def skipped_count = campaign.skipped_count

  private

  def message = @message ||= EmailCampaignMailer.with(campaign:, contact:, to: contact.email || Contact::SAMPLE[:email]).preview.message
end
