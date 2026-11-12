require "rails_helper"

RSpec.describe Widget::VerifyIdentity do
  subject(:verified) { described_class.call(project:, user_id:, user_hash:) }

  let(:project) { create(:project) }
  let(:user_id) { "42" }
  let(:user_hash) { OpenSSL::HMAC.hexdigest("SHA256", project.identity_secret, "42") }

  shared_examples "unverified" do
    it { is_expected.to be(false) }
  end

  context "with the hash the host server signed" do
    it { is_expected.to be(true) }
  end

  context "with an integer user id" do
    let(:user_id) { 42 }

    it { is_expected.to be(true) }
  end

  context "with a hash for another user" do
    let(:user_id) { "43" }

    it_behaves_like "unverified"
  end

  context "with a hash signed by another project's secret" do
    let(:user_hash) { OpenSSL::HMAC.hexdigest("SHA256", create(:project).identity_secret, "42") }

    it_behaves_like "unverified"
  end

  [ nil, "" ].each do |blank|
    context "with a blank user id (#{blank.inspect})" do
      let(:user_id) { blank }

      it_behaves_like "unverified"
    end

    context "with a blank user hash (#{blank.inspect})" do
      let(:user_hash) { blank }

      it_behaves_like "unverified"
    end
  end

  describe ".user_hash" do
    it "is the lowercase hex HMAC-SHA256 of the user id under the project's identity secret" do
      expect(described_class.user_hash(project: project, user_id: 42))
        .to eq(OpenSSL::HMAC.hexdigest("SHA256", project.identity_secret, "42"))
    end
  end
end
