defmodule AlignWeb.Router do
  use Phoenix.Router
  import Phoenix.LiveView.Router

  pipeline :browser do
    plug(:accepts, ["html"])
  end

  scope "/", AlignWeb do
    pipe_through(:browser)
    live("/", LandingLive)
    live("/sessions/:code", SessionLive)
  end
end
