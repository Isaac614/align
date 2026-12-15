defmodule Align.Participant do
  @moduledoc """
  Data structure representing a participant in an Align session.
  """
  defstruct [
    :id,
    :name,
    is_host: false,
    availability: MapSet.new()
  ]
end

"""
MapSet.new([
  {~D[2026-10-28], ~T[09:00:00]},
  {~D[2026-10-28], ~T[09:30:00]},
  {~D[2026-10-28], ~T[10:00:00]},
  {~D[2026-10-30], ~T[14:00:00]}
  ])
"""
