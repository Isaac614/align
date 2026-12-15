defmodule AlignWeb.Endpoint do
  use Phoenix.Endpoint, otp_app: :align
  socket("/live", Phoenix.LiveView.Socket)
  plug(Plug.Static, at: "/", from: :align)
  plug(Plug.Static, at: "/assets", from: :phoenix, only: ~w(phoenix.js))
  plug(Plug.Static, at: "/assets", from: :phoenix_live_view, only: ~w(phoenix_live_view.js))
  plug(Plug.RequestId)
  plug(Plug.Telemetry, event_prefix: [:phoenix, :endpoint])
  plug(AlignWeb.Router)
end
