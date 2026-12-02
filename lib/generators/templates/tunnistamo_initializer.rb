# frozen_string_literal: true

Decidim.omniauth_providers[:tunnistamo] ||= {
  enabled: ENV["OMNIAUTH_TUNNISTAMO_SERVER_URI"].present?,
  server_uri: ENV.fetch("OMNIAUTH_TUNNISTAMO_SERVER_URI", nil),
  client_id: ENV.fetch("OMNIAUTH_TUNNISTAMO_CLIENT_ID", nil),
  client_secret: ENV.fetch("OMNIAUTH_TUNNISTAMO_CLIENT_SECRET", nil),
  icon: "login-box-line"
}
