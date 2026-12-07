# This file is responsible for configuring your application
# and its dependencies with the aid of the Config module.
#
# This configuration file is loaded before any dependency and
# is restricted to this project.

# General application configuration
import Config

config :elixir, :time_zone_database, Tzdata.TimeZoneDatabase
# Use the packaged database; page reads must never trigger network access.
config :tzdata, :autoupdate, :disabled

config :foreman,
  ecto_repos: [Foreman.Repo],
  generators: [timestamp_type: :utc_datetime]

# The banner's Resume (spec decision 4), in ms: how often the runner looks, the least time
# between two starts, and how long a session may stay "starting".
config :foreman, :restart_resume, tick: 1_000, gap: 2_000, timeout: 60_000

config :foreman, Oban,
  repo: Foreman.Repo,
  engine: Oban.Engines.Basic,
  notifier: Oban.Notifiers.Postgres,
  queues: [external_reads: 4, external_writes: 1, previews: 1],
  # Lifeline frees jobs orphaned by a killed worker: unique-while-incomplete sync jobs
  # would otherwise block their repo forever. rescue_after stays above every job timeout.
  plugins: [
    Oban.Plugins.Pruner,
    {Oban.Plugins.Lifeline, rescue_after: :timer.minutes(5)},
    {Oban.Plugins.Cron, crontab: [{"*/10 * * * *", Foreman.Week.HistoryJob}]}
  ]

# Configure the endpoint
config :foreman, ForemanWeb.Endpoint,
  url: [host: "localhost"],
  adapter: Bandit.PhoenixAdapter,
  render_errors: [
    formats: [html: ForemanWeb.ErrorHTML, json: ForemanWeb.ErrorJSON],
    layout: false
  ],
  pubsub_server: Foreman.PubSub,
  live_view: [signing_salt: "Hdaafq5k"]

# Configure the mailer
#
# By default it uses the "Local" adapter which stores the emails
# locally. You can see the emails in your browser, at "/dev/mailbox".
#
# For production it's recommended to configure a different adapter
# at the `config/runtime.exs`.
config :foreman, Foreman.Mailer, adapter: Swoosh.Adapters.Local

# Configure esbuild (the version is required)
config :esbuild,
  version: "0.25.4",
  foreman: [
    args:
      ~w(js/app.js --bundle --target=es2022 --outdir=../priv/static/assets/js --external:/fonts/* --external:/images/* --alias:@=.),
    cd: Path.expand("../assets", __DIR__),
    env: %{"NODE_PATH" => [Path.expand("../deps", __DIR__), Mix.Project.build_path()]}
  ]

# Configure tailwind (the version is required)
config :tailwind,
  version: "4.1.12",
  foreman: [
    args: ~w(
      --input=assets/css/app.css
      --output=priv/static/assets/css/app.css
    ),
    cd: Path.expand("..", __DIR__)
  ]

# Configure Elixir's Logger
config :logger, :default_formatter,
  format: "$time $metadata[$level] $message\n",
  metadata: [:request_id]

# Use Jason for JSON parsing in Phoenix
config :phoenix, :json_library, Jason

# Import environment specific config. This must remain at the bottom
# of this file so it overrides the configuration defined above.
import_config "#{config_env()}.exs"
