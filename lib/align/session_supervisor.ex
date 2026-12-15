defmodule Align.SessionSupervisor do
  use DynamicSupervisor

  def start_link(opts \\ []) do
    DynamicSupervisor.start_link(
      __MODULE__,
      :ok,
      Keyword.put_new(opts, :name, __MODULE__)
    )
  end

  def start_session(code, session) do
    DynamicSupervisor.start_child(
      __MODULE__,
      {Align.SessionServer, {code, session}}
    )
  end

  def stop_session(code) do
    case Registry.lookup(Align.SessionRegistry, code) do
      [{pid, _value}] ->
        DynamicSupervisor.terminate_child(__MODULE__, pid)

      [] ->
        {:error, :room_not_found}
    end
  end

  @impl true
  @spec init(:ok) ::
          {:ok,
           %{
             extra_arguments: list(),
             intensity: non_neg_integer(),
             max_children: :infinity | non_neg_integer(),
             period: pos_integer(),
             strategy: :one_for_one
           }}
  def init(:ok) do
    DynamicSupervisor.init(strategy: :one_for_one)
  end
end
