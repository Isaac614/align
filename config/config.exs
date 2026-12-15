import Config

config :align, AlignWeb.Endpoint,
  adapter: Bandit.PhoenixAdapter,
  url: [host: "localhost"],
  http: [ip: {127, 0, 0, 1}, port: 4000],
  secret_key_base: String.duplicate("0", 64),
  live_view: [signing_salt: "align-development-salt"],
  server: true

config :align, :generators, binary_id: true
