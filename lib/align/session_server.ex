defmodule Align.SessionServer do
  @moduledoc """
  GenServer responsible for the state of one Align room.
  """
  use GenServer

  def via_tuple(code), do: {:via, Registry, {Align.SessionRegistry, code}}

  def start_link({code, session}) do
    GenServer.start_link(__MODULE__, {code, session}, name: via_tuple(code))
  end

  def child_spec(args) do
    %{
      id: {__MODULE__, args},
      start: {__MODULE__, :start_link, [args]},
      restart: :temporary,
      type: :worker
    }
  end

  def join_room(code, {participant_id, participant_name, participant_is_host}) do
    GenServer.call(
      via_tuple(code),
      {:join, {participant_id, participant_name, participant_is_host}}
    )
  end

  def get_session(code) do
    GenServer.call(via_tuple(code), :get_session)
  end

  def set_room_title(code, title) do
    GenServer.call(via_tuple(code), {:set_title, title})
  end

  def set_duration_minutes(code, minutes) do
    GenServer.call(via_tuple(code), {:set_duration, minutes})
  end

  def set_confirmed_window(code, window) do
    GenServer.call(via_tuple(code), {:set_confirmed_window, window})
  end

  def confirm_window(code, participant_id, window) do
    GenServer.call(via_tuple(code), {:confirm, participant_id, window})
  end

  def update_participant_availability(code, participant_id, window, available?) do
    GenServer.call(
      via_tuple(code),
      {:update_participant_availability, participant_id, window, available?}
    )
  end

  defp window_in_past?({date, time}) when is_struct(date, Date) and is_struct(time, Time) do
    {today, current_time} = local_date_time()

    Date.compare(date, today) == :lt or
      (Date.compare(date, today) == :eq and
         Time.compare(time, current_time) == :lt)
  end

  defp window_in_past?(_), do: true

  defp local_date_time do
    {{year, month, day}, {hour, minute, second}} = :calendar.local_time()
    {Date.new!(year, month, day), Time.new!(hour, minute, second)}
  end

  @impl true
  def init({code, session}) do
    {:ok, %{session | room_code: code}}
  end

  @impl true
  def handle_call(
        {:join, {participant_id, participant_name, participant_is_host}},
        _from,
        session
      ) do
    participant_name = String.trim(participant_name)

    cond do
      participant_name == "" ->
        {:reply, {:error, :invalid_name}, session}

      Map.has_key?(session.participants, participant_id) ->
        {:reply, {:error, :already_joined}, session}

      session.status == :confirmed ->
        {:reply, {:error, :already_confirmed}, session}

      true ->
        participant = %Align.Participant{
          id: participant_id,
          name: participant_name,
          is_host: participant_is_host and map_size(session.participants) == 0
        }

        participants = Map.put(session.participants, participant_id, participant)
        updated_session = %{session | participants: participants}
        {:reply, {:ok, participant}, updated_session}
    end
  end

  def handle_call(:get_session, _from, session) do
    {:reply, {:ok, session}, session}
  end

  def handle_call({:update_participant_availability, id, window, available?}, _from, session) do
    cond do
      not Map.has_key?(session.participants, id) ->
        {:reply, {:error, :participant_not_found}, session}

      window_in_past?(window) ->
        {:reply, {:error, :window_in_past}, session}

      not MapSet.member?(session.participants[id].availability, window) and available? == false ->
        {:reply, {:error, :window_not_found}, session}

      session.status == :confirmed ->
        {:reply, {:error, :already_confirmed}, session}

      true ->
        participant = Map.fetch!(session.participants, id)

        updated_availability =
          if available? do
            MapSet.put(participant.availability, window)
          else
            MapSet.delete(participant.availability, window)
          end

        updated_participant = %{
          participant
          | availability: updated_availability
        }

        updated_participants =
          Map.put(
            session.participants,
            id,
            updated_participant
          )

        updated_session = %{
          session
          | participants: updated_participants
        }

        {:reply, {:ok, updated_participant.availability}, updated_session}
    end
  end

  def handle_call({:set_title, title}, _from, session) do
    title = String.trim(title)

    cond do
      title == "" ->
        {:reply, {:error, :invalid_title}, session}

      true ->
        {:reply, {:ok, title}, %{session | title: title}}
    end
  end

  def handle_call({:set_duration, minutes}, _from, session) do
    cond do
      is_float(minutes) ->
        {:reply, {:error, :not_an_int}, session}

      !is_integer(minutes) ->
        {:reply, {:error, :not_a_number}, session}

      minutes != 60 ->
        {:reply, {:error, :invalid_duration}, session}

      true ->
        {:reply, {:ok, minutes}, %{session | duration_minutes: minutes}}
    end
  end

  def handle_call({:set_confirmed_window, window}, _from, session) do
    if window_in_past?(window) do
      {:reply, {:error, :window_in_past}, session}
    else
      updated_session = %{
        session
        | confirmed_window: window,
          status: :confirmed
      }

      {:reply, {:ok, window}, updated_session}
    end
  end

  def handle_call({:confirm, participant_id, window}, _from, session) do
    cond do
      session.status == :confirmed ->
        {:reply, {:error, :already_confirmed}, session}

      not Map.has_key?(session.participants, participant_id) ->
        {:reply, {:error, :participant_not_found}, session}

      not session.participants[participant_id].is_host ->
        {:reply, {:error, :not_host}, session}

      not valid_window?(window, session) ->
        {:reply, {:error, :invalid_window}, session}

      window_in_past?(window) ->
        {:reply, {:error, :window_in_past}, session}

      true ->
        updated = %{session | confirmed_window: window, status: :confirmed}
        {:reply, {:ok, updated}, updated}
    end
  end

  defp valid_window?({date, time}, session) do
    required_slots =
      0..(div(session.duration_minutes, 30) - 1)
      |> Enum.map(&{date, Time.add(time, &1 * 30, :minute)})

    Enum.any?(session.participants, fn {_id, participant} ->
      Enum.all?(required_slots, &MapSet.member?(participant.availability, &1))
    end)
  end

  defp valid_window?(_, _), do: false
end
