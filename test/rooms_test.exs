defmodule Align.RoomsTest do
  use ExUnit.Case, async: false

  alias Align.Rooms

  setup do
    if Process.whereis(Align.SessionRegistry) == nil do
      start_supervised!({Registry, keys: :unique, name: Align.SessionRegistry})
    end

    if Process.whereis(Align.SessionSupervisor) == nil do
      start_supervised!(Align.SessionSupervisor)
    end

    :ok
  end

  test "creates an independent room that can be found and joined" do
    assert {:ok, code} = Rooms.create_room("Exam review", 60)
    assert {:ok, _pid} = Rooms.find_room(code)
    assert {:ok, session} = Rooms.get_session(code)
    assert session.title == "Exam review"
    assert session.duration_minutes == 60

    assert {:ok, participant} = Rooms.join_room(code, "host-1", "Isaac", true)
    assert participant.is_host
    assert {:ok, _} = Rooms.join_room(code, "student-2", "Maya", false)

    assert {:ok, session} = Rooms.get_session(code)
    assert map_size(session.participants) == 2
  end

  test "rejects invalid room input" do
    assert {:error, :invalid_title} = Rooms.create_room("   ", 60)
    assert {:error, :invalid_duration} = Rooms.create_room("Study", 45)
    assert {:error, :room_not_found} = Rooms.get_session("MISSING")
  end
end
