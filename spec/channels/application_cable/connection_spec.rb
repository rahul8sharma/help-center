require "rails_helper"

RSpec.describe ApplicationCable::Connection, type: :channel do
  it "identifies a signed-in user from the session cookie" do
    session = create(:session)
    cookies.signed[:session_id] = session.id

    connect "/cable"

    expect(connection.current_user).to eq(session.user)
  end

  it "rejects anyone else" do
    expect { connect "/cable" }.to have_rejected_connection
  end
end
