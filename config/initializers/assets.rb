# frozen_string_literal: true

Rails.application.configure do
  # Version of your assets, change this if you want to expire all your assets.
  # Metamaps.ServerData.js.erb bakes ENV values into a cached asset, so a second local
  # server with different ENV (the e2e tests) sets its own version to get its own cache.
  config.assets.version = ENV.fetch('ASSETS_VERSION', '2.0')
  config.assets.quiet = true

  # Add additional assets to the asset load path
  # Rails.application.config.assets.paths << Emoji.images_path

  # Precompile additional assets.
  # application.js, application.css, and all non-JS/CSS in app/assets folder are already added.
  config.assets.precompile += %w[webpacked/metamaps.bundle.js]
end
