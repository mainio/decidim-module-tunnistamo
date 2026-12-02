# frozen_string_literal: true

require "decidim/tunnistamo/test/runtime"

Decidim.omniauth_providers[:tunnistamo] ||= {
  enabled: true,
  server_uri: ENV.fetch("OMNIAUTH_TUNNISTAMO_SERVER_URI", "https://auth.tunnistamo-test.fi"),
  client_id: ENV.fetch("OMNIAUTH_TUNNISTAMO_CLIENT_ID", "client_id"),
  client_secret: ENV.fetch("OMNIAUTH_TUNNISTAMO_CLIENT_SECRET", "client_secret"),
  icon: "login-box-line"
}

Decidim::Tunnistamo::Test::Runtime.initialize
