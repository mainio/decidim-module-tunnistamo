# frozen_string_literal: true

require "spec_helper"

describe "OmniauthLogin" do
  let(:organization) { create(:organization) }

  context "when omniauth login" do
    let(:omniauth_hash) do
      OmniAuth::AuthHash.new(
        provider:,
        uid: auth_uid,
        info: {
          email:,
          name: tunnistamo_user_name
        }
      )
    end
    let(:tunnistamo_user_name) { "Tunnistamo User" }
    let(:email) { Faker::Internet.email }
    let(:auth_uid) { "123545" }
    let(:provider) { :tunnistamo }

    before do
      OmniAuth.config.test_mode = true
      OmniAuth.config.mock_auth[:tunnistamo] = omniauth_hash
      switch_to_host(organization.host)
      visit decidim.root_path
    end

    context "when confirm emails is not enabled" do
      it "confirms user without email confirmation process" do
        tunnistamo_login
        visit decidim.account_path
        expect(page).to have_field("user_email", with: email)
        expect(Decidim::User.count).to eq(1)
        expect(Decidim::User.find_by(email:).confirmed_at).to be_between(1.minute.ago, Time.current)
      end
    end

    context "when confirm emails is set to true" do
      before do
        allow(Decidim::User).to receive(:allow_unconfirmed_access_for).and_return(1000.days)
        allow(Decidim::Tunnistamo).to receive(:confirm_emails).and_return(true)
      end

      context "when there is another identity" do
        let!(:identity) { create(:identity, user: another_user, provider:, organization:) }
        let(:another_user) { create(:user, :confirmed, organization:, email: another_email) }
        let(:another_email) { Faker::Internet.unique.email }

        context "and another tunnistamo identity has taken email already" do
          let(:another_email) { email }

          before { tunnistamo_login }

          describe "confirmation of email address" do
            before do
              click_on "Send confirmation code"
            end

            it "shows that email is already taken" do
              expect(page).to have_content("The email address you entered is already marked for another user on this service. Please use a different email address or contact the service administrators")
            end
          end
        end

        it "adds another identity and confirms email normally" do
          tunnistamo_login
          expect(Decidim::User.last.confirmed_at).to be_nil
          click_on "Send confirmation code"
          fill_in :tunnistamo_code_confirmation_code, with: code_from_email
          click_on "Confirm the email address"
          expect(page).to have_content("Email successfully confirmed")
          expect(Decidim::User.count).to eq(2)
          confirmed_user = Decidim::User.last
          expect(confirmed_user.email).to eq(email)
          expect(confirmed_user.tunnistamo_email_sent_to).to eq(email)
          expect(confirmed_user.confirmed_at).to be_between(1.minute.ago, Time.current)
          expect(Decidim::Identity.count).to eq(2)
        end
      end

      context "when existing identity" do
        let!(:identity) { create(:identity, user:, provider:, uid: auth_uid, organization:) }
        let(:user) { create(:user, email:, organization:, accepted_tos_version: nil) }
        let(:change_email) { Faker::Internet.unique.email }

        context "and devise's confirmation sent at is expired" do
          before do
            Decidim::User.last.update(confirmation_sent_at: 2.years.ago)
          end

          it "can confirm different email address" do
            tunnistamo_login
            fill_in :ask_email_email, with: change_email
            click_on "Send confirmation code"
            fill_in :tunnistamo_code_confirmation_code, with: code_from_email
            click_on "Confirm the email address"
            expect(page).to have_content("Email successfully confirmed")
            expect(Decidim::Identity.count).to eq(1)
            expect(Decidim::Identity.last.user.email).to eq(change_email)
            expect(Decidim::Identity.last.user.confirmed_at).to be_between(1.minute.ago, Time.current)
          end
        end
      end

      context "and there is another tunnistamo authorization already" do
        let!(:authorization) { create(:authorization, name: "tunnistamo_idp", user: another_user, organization:) }
        let(:another_user) { create(:user, :confirmed, organization:, email: another_email) }
        let(:another_email) { Faker::Internet.unique.email }

        before { tunnistamo_login }

        context "when another user with tunnistamo authorization has same email" do
          let(:another_email) { email }

          describe "confirmation of email address" do
            before do
              click_on "Send confirmation code"
            end

            it "shows that email is already taken" do
              expect(page).to have_content("The email address you entered is already marked for another user on this service. Please use a different email address or contact the service administrators")
            end
          end
        end

        it "adds another authorization and confirms email normally" do
          expect(Decidim::User.last.confirmed_at).to be_nil
          click_on "Send confirmation code"
          fill_in :tunnistamo_code_confirmation_code, with: code_from_email
          click_on "Confirm the email address"
          expect(page).to have_content("Email successfully confirmed")
          expect(Decidim::User.count).to eq(2)
          confirmed_user = Decidim::User.last
          expect(confirmed_user.email).to eq(email)
          expect(confirmed_user.tunnistamo_email_sent_to).to eq(email)
          expect(confirmed_user.confirmed_at).to be_between(1.minute.ago, Time.current)
          expect(Decidim::Authorization.count).to eq(2)
        end
      end

      describe "accepting tos agreement and double authentication" do
        before do
          tunnistamo_login
          find_by_id("trigger-dropdown-account").click
          click_on "Log out"
          click_on "Log in", match: :first
          click_on "Log in with Tunnistamo"
        end

        it "doesnt confirm user" do
          expect(page).to have_content("Successfully authenticated from Tunnistamo account")
          expect(Decidim::User.last.tos_accepted?).to be(true)
          expect(Decidim::User.last.confirmed_at).to be_nil
        end
      end

      describe "redirects before sign in path after sign in" do
        let!(:participatory_process) { create(:participatory_process, organization:) }
        let(:process_path) { decidim_participatory_processes.participatory_process_path(participatory_process.slug) }

        before do
          visit process_path
          tunnistamo_login
        end

        it "submitting the code" do
          click_on "Send confirmation code"
          fill_in :tunnistamo_code_confirmation_code, with: code_from_email
          click_on "Confirm the email address"

          expect(page).to have_content("Email successfully confirmed")
          expect(page).to have_current_path process_path
          user = Decidim::User.find_by(email:)
          expect(user.confirmed_at).to be_between(1.minute.ago, Time.current)
        end

        it "clicking email link" do
          click_on "Send confirmation code"
          visit last_email_first_link

          expect(page).to have_content("Email successfully confirmed")
          expect(page).to have_current_path process_path
          user = Decidim::User.find_by(email:)
          expect(user.confirmed_at).to be_between(1.minute.ago, Time.current)
        end
      end
    end
  end

  def tunnistamo_login
    click_on "Log in", match: :first
    click_on "Log in with Tunnistamo"
    click_on "I agree with these terms"
  end

  def code_from_email
    expect(page).to have_content("Confirmation code has been sent to your email")
    content = Nokogiri::HTML(last_email_body).css("div#code").first.children.first.content
    content.scan(/\d+/).first
  end
end
