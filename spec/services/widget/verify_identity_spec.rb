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

  context "with a user id containing the \"|\" separator, even when its hash is genuine" do
    let(:user_id) { "42|admin" }
    let(:user_hash) { OpenSSL::HMAC.hexdigest("SHA256", project.identity_secret, "42|admin") }

    it_behaves_like "unverified"
  end

  context "with a hash for another user" do
    let(:user_id) { "43" }

    it_behaves_like "unverified"
  end

  context "with a hash signed by another project's secret" do
    let(:user_hash) { OpenSSL::HMAC.hexdigest("SHA256", create(:project).identity_secret, "42") }

    it_behaves_like "unverified"
  end

  context "with role keys the host server signed" do
    subject(:verified) { described_class.call(project:, user_id:, user_hash:, roles:) }

    let(:roles) { [ "exhibitor", "buyer" ] }
    let(:user_hash) { OpenSSL::HMAC.hexdigest("SHA256", project.identity_secret, "42|buyer,exhibitor") }

    it { is_expected.to be(true) }

    context "when the visitor claims another role" do
      let(:roles) { [ "exhibitor", "buyer", "admin" ] }

      it_behaves_like "unverified"
    end

    context "when the hash only covers the user id" do
      let(:user_hash) { OpenSSL::HMAC.hexdigest("SHA256", project.identity_secret, "42") }

      it_behaves_like "unverified"
    end
  end

  context "with a hash that covers roles the visitor doesn't send" do
    let(:user_hash) { OpenSSL::HMAC.hexdigest("SHA256", project.identity_secret, "42|exhibitor") }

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

    it "signs the user id and the normalized role keys when there are roles" do
      expect(described_class.user_hash(project: project, user_id: 42, roles: [ " Exhibitor", "buyer", "exhibitor" ]))
        .to eq(OpenSSL::HMAC.hexdigest("SHA256", project.identity_secret, "42|buyer,exhibitor"))
    end

    it "signs only the user id when every role is blank" do
      expect(described_class.user_hash(project: project, user_id: 42, roles: [ " ", nil ]))
        .to eq(described_class.user_hash(project: project, user_id: 42))
    end
  end

  describe ".normalize_roles" do
    it "trims, lowercases, drops blanks and duplicates, and sorts" do
      expect(described_class.normalize_roles([ " Exhibitor ", "buyer", "", nil, "EXHIBITOR", :admin ]))
        .to eq([ "admin", "buyer", "exhibitor" ])
    end

    [ nil, [], "" ].each do |none|
      it "is empty for #{none.inspect}" do
        expect(described_class.normalize_roles(none)).to eq([])
      end
    end

    it "drops values that aren't valid role keys, so none can carry the \"|\" or \",\" separators" do
      expect(described_class.normalize_roles([ "exhibitor", "admin|sm", "a,b", "show manager" ])).to eq([ "exhibitor" ])
    end

    it "wraps a single role key" do
      expect(described_class.normalize_roles("Exhibitor")).to eq([ "exhibitor" ])
    end
  end
end
