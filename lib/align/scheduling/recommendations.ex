defmodule Align.Scheduling.Recommendations do
  @moduledoc "Pure recommendation functions over availability slots."
  alias Align.Participant

  def recommend(participants, 60) when is_list(participants) do
    participants
    |> availability_map()
    |> Enum.sort_by(fn {slot, ids} -> {-length(ids), slot} end)
    |> Enum.take(3)
    |> Enum.map(fn {{date, time} = start, ids} ->
      %{
        start: start,
        end: {date, Time.add(time, 60, :minute)},
        participant_ids: ids,
        available_count: length(ids)
      }
    end)
  end

  def recommend(participants, duration_minutes \\ 30) when is_list(participants) do
    slots = availability_map(participants)

    if duration_minutes <= 30 do
      slots |> Enum.sort_by(fn {slot, ids} -> {-length(ids), slot} end) |> Enum.take(3)
    else
      blocks = max(div(duration_minutes, 30), 1)

      slots
      |> Enum.map(fn {{date, time} = start, _ids} ->
        window_slots = Enum.map(0..(blocks - 1), &{date, Time.add(time, &1 * 30, :minute)})
        ids = common_participants(window_slots, slots)

        %{
          start: start,
          end: {date, Time.add(time, duration_minutes, :minute)},
          participant_ids: ids,
          available_count: length(ids)
        }
      end)
      |> Enum.filter(&(&1.available_count > 0))
      |> Enum.sort_by(&{-&1.available_count, &1.start})
      |> Enum.take(3)
    end
  end

  defp availability_map(participants) do
    Enum.reduce(participants, %{}, fn %Participant{id: id, availability: availability}, acc ->
      Enum.reduce(availability, acc, fn slot, result ->
        Map.update(result, slot, [id], &[id | &1])
      end)
    end)
    |> Map.new(fn {slot, ids} -> {slot, Enum.sort(ids)} end)
  end

  defp common_participants([], _slots), do: []

  defp common_participants([first | rest], slots) do
    rest
    |> Enum.reduce(MapSet.new(Map.get(slots, first, [])), fn slot, ids ->
      MapSet.intersection(ids, MapSet.new(Map.get(slots, slot, [])))
    end)
    |> MapSet.to_list()
    |> Enum.sort()
  end
end
