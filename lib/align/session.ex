defmodule Align.Session do
  @moduledoc """
  Data structure representing one Align room.
  """

  defstruct [
    :id,
    :room_code,
    :title,
    :duration_minutes,
    status: :scheduling,
    participants: %{},
    confirmed_window: nil
  ]
end
