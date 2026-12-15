defmodule Align do
  use Application

  @impl true
  def start(_type, _args) do
    children = [
      {Registry, keys: :unique, name: Align.SessionRegistry},
      {Phoenix.PubSub, name: Align.PubSub},
      {Align.SessionSupervisor, []},
      AlignWeb.Endpoint
    ]

    opts = [strategy: :one_for_one, name: Align.Supervisor]
    Supervisor.start_link(children, opts)
  end

  @impl true
  def config_change(changed, _new, removed), do: AlignWeb.Endpoint.config_change(changed, removed)
end
