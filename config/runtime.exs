import Config

role = System.get_env("FOREMAN_ROLE", "all")

unless role in ["web", "worker", "all"] do
  raise "FOREMAN_ROLE must be web, worker or all"
end

config :foreman, :role, role

if config_env() not in [:test, :acceptance] do
  config :foreman,
    config_directory: System.get_env("FOREMAN_CONFIG_DIR", Path.expand("~/.config/foreman")),
    discovery_root: System.get_env("FOREMAN_DISCOVERY_ROOT", Path.expand("~/dev")),
    coordinator_workdir: System.get_env("FOREMAN_COORDINATOR_WORKDIR", Path.expand("~/dev/music"))
end

# config/runtime.exs is executed for all environments, including
# during releases. It is executed after compilation and before the
# system starts, so it is typically used to load production configuration
# and secrets from environment variables or elsewhere. Do not define
# any compile-time configuration in here, as it won't be applied.
# The block below contains prod specific runtime configuration.

# ## Using releases
#
# If you use `mix release`, you need to explicitly enable the server
# by passing the PHX_SERVER=true when you start it:
#
#     PHX_SERVER=true bin/foreman start
#
# Alternatively, you can use `mix phx.gen.release` to generate a `bin/server`
# script that automatically sets the env var above.
if System.get_env("PHX_SERVER") do
  config :foreman, ForemanWeb.Endpoint, server: true
end

default_port = if config_env() == :test, do: "4002", else: "4747"
port = String.to_integer(System.get_env("PORT", default_port))
config :foreman, ForemanWeb.Endpoint, http: [ip: {127, 0, 0, 1}, port: port]

if config_env() == :dev do
  if database_url = System.get_env("DATABASE_URL") do
    config :foreman, Foreman.Repo, url: database_url
  end

  # Scratch boards only; Foreman.ScratchReplyDelay keeps it off on port 4747 and foreman_dev.
  if delay = System.get_env("FOREMAN_SCRATCH_REPLY_DELAY_MS") do
    config :foreman, scratch_reply_delay_ms: String.to_integer(delay)
  end
end

# The tmux server holding coordinator-launched (pi) windows that Continue may type into;
# "foreman" when the coordinator itself runs on the board-owned server.
if socket = System.get_env("FOREMAN_PLANNING_TMUX_SOCKET") do
  config :foreman, planning_tmux_socket: socket
end

if socket = System.get_env("FOREMAN_EXTERNAL_TMUX_SOCKET") do
  config :foreman, external_tmux_socket: socket
end

# Pi's own session directory override: Resume looks for a build's session file there
# (Pi keeps the files flat in it; see Foreman.AgentSessions.pi_session_file/2).
if dir = System.get_env("PI_CODING_AGENT_SESSION_DIR") do
  config :foreman, pi_sessions_dir: dir
end

if config_env() == :prod do
  database_url =
    System.get_env("DATABASE_URL") ||
      raise """
      environment variable DATABASE_URL is missing.
      For example: ecto://USER:PASS@HOST/DATABASE
      """

  maybe_ipv6 = if System.get_env("ECTO_IPV6") in ~w(true 1), do: [:inet6], else: []

  config :foreman, Foreman.Repo,
    # ssl: true,
    url: database_url,
    pool_size: String.to_integer(System.get_env("POOL_SIZE") || "10"),
    # For machines with several cores, consider starting multiple pools of `pool_size`
    # pool_count: 4,
    socket_options: maybe_ipv6

  # The secret key base is used to sign/encrypt cookies and other secrets.
  # A default value is used in config/dev.exs and config/test.exs but you
  # want to use a different value for prod and you most likely don't want
  # to check this value into version control, so we use an environment
  # variable instead.
  secret_key_base =
    if role in ["web", "all"] do
      System.get_env("SECRET_KEY_BASE") ||
        raise """
        environment variable SECRET_KEY_BASE is missing.
        You can generate one by calling: mix phx.gen.secret
        """
    end

  host = "127.0.0.1"

  config :foreman, ForemanWeb.Endpoint,
    url: [host: host, port: port, scheme: "http"],
    # Loopback-only server: the browser may name it either way (WSL forwards localhost).
    check_origin: ["//127.0.0.1", "//localhost"],
    http: [
      ip: {127, 0, 0, 1}
    ],
    secret_key_base: secret_key_base

  # ## SSL Support
  #
  # To get SSL working, you will need to add the `https` key
  # to your endpoint configuration:
  #
  #     config :foreman, ForemanWeb.Endpoint,
  #       https: [
  #         ...,
  #         port: 443,
  #         cipher_suite: :strong,
  #         keyfile: System.get_env("SOME_APP_SSL_KEY_PATH"),
  #         certfile: System.get_env("SOME_APP_SSL_CERT_PATH")
  #       ]
  #
  # The `cipher_suite` is set to `:strong` to support only the
  # latest and more secure SSL ciphers. This means old browsers
  # and clients may not be supported. You can set it to
  # `:compatible` for wider support.
  #
  # `:keyfile` and `:certfile` expect an absolute path to the key
  # and cert in disk or a relative path inside priv, for example
  # "priv/ssl/server.key". For all supported SSL configuration
  # options, see https://hexdocs.pm/plug/Plug.SSL.html#configure/1
  #
  # We also recommend setting `force_ssl` in your config/prod.exs,
  # ensuring no data is ever sent via http, always redirecting to https:
  #
  #     config :foreman, ForemanWeb.Endpoint,
  #       force_ssl: [hsts: true]
  #
  # Check `Plug.SSL` for all available options in `force_ssl`.

  # ## Configuring the mailer
  #
  # In production you need to configure the mailer to use a different adapter.
  # Here is an example configuration for Mailgun:
  #
  #     config :foreman, Foreman.Mailer,
  #       adapter: Swoosh.Adapters.Mailgun,
  #       api_key: System.get_env("MAILGUN_API_KEY"),
  #       domain: System.get_env("MAILGUN_DOMAIN")
  #
  # Most non-SMTP adapters require an API client. Swoosh supports Req, Hackney,
  # and Finch out-of-the-box. This configuration is typically done at
  # compile-time in your config/prod.exs:
  #
  #     config :swoosh, :api_client, Swoosh.ApiClient.Req
  #
  # See https://hexdocs.pm/swoosh/Swoosh.html#module-installation for details.
end
