defmodule Align.SessionServerTest do
  use ExUnit.Case, async: true

  alias Align.Participant
  alias Align.Session
  alias Align.SessionServer

  setup do
    room_code = "ROOM_#{System.unique_integer([:positive])}"

    session = %Session{
      room_code: room_code,
      title: "Study session",
      duration_minutes: 60,
      participants: %{}
    }

    %{
      room_code: room_code,
      session: session
    }
  end

  test "Start Server", %{room_code: room_code, session: session} do
    pid = start_supervised!({SessionServer, {room_code, session}})

    assert Process.alive?(pid)

    assert {:ok, state} = SessionServer.get_session(room_code)

    assert state.room_code == room_code
    assert state.title == "Study session"
    assert state.status == :scheduling
    assert state.participants == %{}
  end

  test "Join Participant Accept Condition", %{room_code: room_code, session: session} do
    start_supervised!({SessionServer, {room_code, session}})

    participant_info = {1, "Isaac", true}

    assert {:ok, participant} = SessionServer.join_room(room_code, participant_info)

    assert participant.name == "Isaac"
    assert participant.id == 1
    assert participant.is_host == true

    assert {:ok, state} = SessionServer.get_session(room_code)

    assert map_size(state.participants) == 1
    assert state.participants[1].name == "Isaac"
  end

  test "Join Participant Reject Conditions", %{room_code: room_code, session: session} do
    start_supervised!({SessionServer, {room_code, session}})

    participant_info = {1, "Isaac", true}
    participant_info_2 = {1, "John", false}
    participant_info_3 = {3, "   ", false}
    participant_info_4 = {4, "Amy", false}

    assert {:ok, participant} = SessionServer.join_room(room_code, participant_info)
    assert {:error, :already_joined} = SessionServer.join_room(room_code, participant_info_2)
    assert {:error, :invalid_name} = SessionServer.join_room(room_code, participant_info_3)
    SessionServer.set_confirmed_window(room_code, {~D[3000-10-24], ~T[10:00:00]})

    assert {:error, :already_confirmed} = SessionServer.join_room(room_code, participant_info_4)

    assert participant.name == "Isaac"
    assert participant.id == 1
    assert participant.is_host == true

    assert {:ok, state} = SessionServer.get_session(room_code)

    assert map_size(state.participants) == 1
    assert state.participants[1].name == "Isaac"
  end

  test "Join Multiple Participants", %{room_code: room_code, session: session} do
    start_supervised!({SessionServer, {room_code, session}})

    assert {:ok, first_participant} = SessionServer.join_room(room_code, {1, "Isaac", true})

    assert {:ok, second_participant} = SessionServer.join_room(room_code, {2, "Ada", false})

    assert first_participant.is_host == true
    assert second_participant.is_host == false

    assert {:ok, state} = SessionServer.get_session(room_code)

    assert map_size(state.participants) == 2
    assert state.participants[1].name == "Isaac"
    assert state.participants[2].name == "Ada"
  end

  test "Start With Participants" do
    room_code = "ROOM_#{System.unique_integer([:positive])}"

    participants = %{
      1 => %Participant{
        id: 1,
        availability: MapSet.new()
      },
      2 => %Participant{
        id: 2,
        availability: MapSet.new()
      }
    }

    session = %Session{
      room_code: room_code,
      title: "Study session",
      duration_minutes: 60,
      participants: participants
    }

    start_supervised!({SessionServer, {room_code, session}})

    assert {:ok, state} = SessionServer.get_session(room_code)

    assert state.room_code == room_code
    assert state.title == "Study session"
    assert state.status == :scheduling
    assert map_size(state.participants) == 2
  end

  test "Setters Acception Conditions" do
    room_code = "ROOM_#{System.unique_integer([:positive])}"

    session = %Session{
      room_code: room_code,
      title: "Study session",
      duration_minutes: 60,
      participants: %{}
    }

    start_supervised!({SessionServer, {room_code, session}})

    assert {:ok, _state} = SessionServer.get_session(room_code)

    assert {:ok, "New Title"} = SessionServer.set_room_title(room_code, "New Title")
    assert {:ok, 60} = SessionServer.set_duration_minutes(room_code, 60)
    window = {~D[3000-10-24], ~T[10:00:00]}
    assert {:ok, window} = SessionServer.set_confirmed_window(room_code, window)

    {:ok, updated_session} = SessionServer.get_session(room_code)

    assert updated_session.title == "New Title"
    assert updated_session.duration_minutes == 60
    assert updated_session.confirmed_window == window
    assert updated_session.status == :confirmed
  end

  test "Setters Reject Conditions" do
    room_code = "ROOM_#{System.unique_integer([:positive])}"

    session = %Session{
      room_code: room_code,
      title: "Study session",
      duration_minutes: 60,
      participants: %{}
    }

    start_supervised!({SessionServer, {room_code, session}})

    assert {:ok, _state} = SessionServer.get_session(room_code)

    assert {:error, :invalid_title} = SessionServer.set_room_title(room_code, "")
    assert {:error, :invalid_duration} = SessionServer.set_duration_minutes(room_code, 30)
    window = {~D[2025-10-24], ~T[10:00:00]}
    assert {:error, :window_in_past} = SessionServer.set_confirmed_window(room_code, window)

    one_hour_ago =
      DateTime.utc_now()
      |> DateTime.add(-3600, :second)

    window_2 = {
      DateTime.to_date(one_hour_ago),
      DateTime.to_time(one_hour_ago)
    }

    assert {:error, :window_in_past} = SessionServer.set_confirmed_window(room_code, window_2)
    {:ok, updated_session} = SessionServer.get_session(room_code)

    assert updated_session.title == "Study session"
    assert updated_session.duration_minutes == 60
    assert updated_session.confirmed_window == nil
    assert updated_session.status == :scheduling
  end

  test "Update Participant Availability" do
    room_code = "ROOM_#{System.unique_integer([:positive])}"

    slot_a = {~D[3000-10-24], ~T[10:00:00]}
    slot_b = {~D[3000-10-24], ~T[11:00:00]}
    slot_c = {~D[2000-10-24], ~T[11:00:00]}

    participants = %{
      1 => %Participant{id: 1, availability: MapSet.new([slot_a])}
    }

    session = %Session{
      room_code: room_code,
      title: "Study session",
      duration_minutes: 60,
      participants: participants
    }

    start_supervised!({SessionServer, {room_code, session}})

    assert {:ok, _state} = SessionServer.get_session(room_code)

    assert {:ok, availability} =
             SessionServer.update_participant_availability(room_code, 1, slot_b, true)

    assert MapSet.size(availability) == 2
    {:ok, updated_session} = SessionServer.get_session(room_code)
    assert MapSet.size(updated_session.participants[1].availability) == 2

    assert {:ok, availability} =
             SessionServer.update_participant_availability(room_code, 1, slot_a, false)

    assert MapSet.size(availability) == 1
    {:ok, updated_session} = SessionServer.get_session(room_code)
    assert MapSet.size(updated_session.participants[1].availability) == 1

    assert {:error, :window_not_found} =
             SessionServer.update_participant_availability(room_code, 1, slot_a, false)

    {:ok, updated_session} = SessionServer.get_session(room_code)
    assert MapSet.size(updated_session.participants[1].availability) == 1

    assert {:error, :window_in_past} =
             SessionServer.update_participant_availability(room_code, 1, slot_c, true)

    {:ok, updated_session} = SessionServer.get_session(room_code)
    assert MapSet.size(updated_session.participants[1].availability) == 1

    one_hour_ago =
      DateTime.utc_now()
      |> DateTime.add(-3600, :second)

    window_2 = {
      DateTime.to_date(one_hour_ago),
      DateTime.to_time(one_hour_ago)
    }

    assert {:error, :window_in_past} = SessionServer.set_confirmed_window(room_code, window_2)
    {:ok, updated_session} = SessionServer.get_session(room_code)

    assert updated_session.title == "Study session"
    assert updated_session.duration_minutes == 60
    assert updated_session.confirmed_window == nil
    assert updated_session.status == :scheduling
  end
end
