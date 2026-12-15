defmodule Align.Rooms do
  @moduledoc "Application-facing room lifecycle and room commands."

  alias Align.{Session, SessionServer}

  def topic(code), do: "session:#{normalize_code(code)}"

  def create_room(title, duration_minutes) do
    cond do
      not is_binary(title) or String.trim(title) == "" ->
        {:error, :invalid_title}

      duration_minutes != 60 ->
        {:error, :invalid_duration}

      true ->
        code = generate_code()

        session = %Session{
          room_code: code,
          title: String.trim(title),
          duration_minutes: duration_minutes
        }

        case Align.SessionSupervisor.start_session(code, session) do
          {:ok, _pid} -> {:ok, code}
          {:error, {:already_started, _}} -> create_room(title, duration_minutes)
          error -> error
        end
    end
  end

  def find_room(code) do
    case Registry.lookup(Align.SessionRegistry, normalize_code(code)) do
      [{pid, _}] -> {:ok, pid}
      [] -> {:error, :room_not_found}
    end
  end

  def get_session(code), do: call(code, &SessionServer.get_session/1)

  def join_room(code, id, name, is_host),
    do: mutate(code, &SessionServer.join_room(&1, {id, name, is_host}))

  def toggle_availability(code, id, window, available?),
    do: mutate(code, &SessionServer.update_participant_availability(&1, id, window, available?))

  def confirm_window(code, id, window),
    do: mutate(code, &SessionServer.confirm_window(&1, id, window))

  defp call(code, fun) do
    normalized = normalize_code(code)
    with {:ok, _pid} <- find_room(normalized), do: fun.(normalized)
  end

  defp mutate(code, fun) do
    normalized = normalize_code(code)

    with {:ok, _} <- find_room(normalized),
         {:ok, result} <- fun.(normalized),
         {:ok, session} <- SessionServer.get_session(normalized) do
      Phoenix.PubSub.broadcast(Align.PubSub, topic(normalized), {:room_updated, session})
      {:ok, result}
    end
  end

  defp normalize_code(code), do: code |> to_string() |> String.trim() |> String.upcase()

  defp generate_code,
    do: :crypto.strong_rand_bytes(3) |> Base.encode32(case: :upper, padding: false)
end
