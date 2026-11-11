# An anonymous, long-lived id for help-center visitors so feedback counts one
# reaction per person.
module VisitorIdentification
  extend ActiveSupport::Concern

  private

  def visitor_token
    cookies.signed[:hc_visitor] ||= { value: SecureRandom.uuid, expires: 1.year, httponly: true, same_site: :lax }
    cookies.signed[:hc_visitor]
  end
end
