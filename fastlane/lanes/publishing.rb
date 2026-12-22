# Apple Developer signing & publishing lanes.
# Separated from fastlane/Fastfile because no Apple Developer account is
# connected yet. Complete setup and verification in PR 9b before iOS launch.

def require_apple_env!(keys)
  missing = keys.select { |key| ENV[key].to_s.strip.empty? }
  return if missing.empty?

  UI.user_error!(
    "Missing required Apple Developer env vars: #{missing.join(', ')}. " \
    "Copy .env.example to .env and finish PR 9b before running publishing lanes."
  )
end

def asc_api_key
  require_apple_env!(%w[ASC_KEY_ID ASC_ISSUER_ID ASC_KEY_FILEPATH])
  app_store_connect_api_key(
    key_id: ENV["ASC_KEY_ID"],
    issuer_id: ENV["ASC_ISSUER_ID"],
    key_filepath: ENV["ASC_KEY_FILEPATH"],
    in_house: false
  )
end

platform :ios do
  desc "[Requires Apple Developer account] Sync Match certificates & profiles"
  lane :sync_certs do |options|
    require_apple_env!(%w[APP_IDENTIFIER APPLE_TEAM_ID MATCH_GIT_URL])
    match_type = options[:type] || "appstore"
    match(
      type: match_type,
      readonly: options.fetch(:readonly, ENV["CI"] == "true")
    )
  end

  desc "[Requires Apple Developer account] Build and upload a beta to TestFlight"
  lane :beta do
    require_apple_env!(%w[APP_IDENTIFIER APPLE_TEAM_ID MATCH_GIT_URL IOS_WORKSPACE IOS_SCHEME])
    api_key = asc_api_key
    match(type: "appstore", readonly: ENV["CI"] == "true", api_key: api_key)
    build_app(
      workspace: ENV["IOS_WORKSPACE"],
      scheme: ENV["IOS_SCHEME"],
      export_method: "app-store"
    )
    upload_to_testflight(
      api_key: api_key,
      skip_waiting_for_build_processing: true
    )
  end

  desc "[Requires Apple Developer account] Build and submit to App Store Connect"
  lane :release do
    require_apple_env!(%w[APP_IDENTIFIER APPLE_TEAM_ID MATCH_GIT_URL IOS_WORKSPACE IOS_SCHEME])
    api_key = asc_api_key
    match(type: "appstore", readonly: ENV["CI"] == "true", api_key: api_key)
    build_app(
      workspace: ENV["IOS_WORKSPACE"],
      scheme: ENV["IOS_SCHEME"],
      export_method: "app-store"
    )
    upload_to_app_store(
      api_key: api_key,
      submit_for_review: false,
      skip_metadata: true,
      skip_screenshots: true
    )
  end
end
