defmodule Align.Scheduling.RecommendationsTest do
  use ExUnit.Case, async: true

  alias Align.Participant
  alias Align.Scheduling.Recommendations

  test "Happy Path 1" do
    slot_a = {~D[2026-10-24], ~T[10:00:00]}
    slot_b = {~D[2026-10-24], ~T[11:00:00]}
    slot_c = {~D[2026-10-24], ~T[12:00:00]}

    participants = [
      %Participant{id: 1, availability: MapSet.new([slot_a, slot_b])},
      %Participant{id: 2, availability: MapSet.new([slot_a, slot_b])},
      %Participant{id: 3, availability: MapSet.new([slot_a, slot_c])}
    ]

    result = Recommendations.recommend(participants)

    assert result == [{slot_a, [1, 2, 3]}, {slot_b, [1, 2]}, {slot_c, [3]}]
  end

  test "Happy Path 2" do
    slot_a = {~D[2026-10-24], ~T[10:00:00]}
    slot_b = {~D[2026-10-24], ~T[11:00:00]}
    slot_c = {~D[2026-10-24], ~T[12:00:00]}
    slot_d = {~D[2026-10-24], ~T[13:00:00]}
    slot_e = {~D[2026-10-24], ~T[14:00:00]}

    participants = [
      %Participant{id: 1, availability: MapSet.new([slot_a, slot_b, slot_d, slot_e])},
      %Participant{id: 2, availability: MapSet.new([slot_a, slot_b])},
      %Participant{id: 3, availability: MapSet.new([slot_a, slot_c])},
      %Participant{id: 4, availability: MapSet.new([slot_a, slot_c])},
      %Participant{id: 5, availability: MapSet.new([slot_a])}
    ]

    result = Recommendations.recommend(participants)

    assert result == [{slot_a, [1, 2, 3, 4, 5]}, {slot_b, [1, 2]}, {slot_c, [3, 4]}]
  end

  test "One Participant" do
    slot_a = {~D[2026-10-24], ~T[10:00:00]}
    slot_b = {~D[2026-10-24], ~T[11:00:00]}
    slot_c = {~D[2026-10-24], ~T[12:00:00]}

    participants = [
      %Participant{id: 1, availability: MapSet.new([slot_b, slot_c, slot_a])}
    ]

    result = Recommendations.recommend(participants)

    assert result == [{slot_a, [1]}, {slot_b, [1]}, {slot_c, [1]}]
  end

  test "No Common Time" do
    slot_a = {~D[2026-10-24], ~T[10:00:00]}
    slot_b = {~D[2026-10-24], ~T[11:00:00]}
    slot_c = {~D[2026-10-24], ~T[12:00:00]}

    participants = [
      %Participant{id: 1, availability: MapSet.new([slot_a])},
      %Participant{id: 2, availability: MapSet.new([slot_b])},
      %Participant{id: 3, availability: MapSet.new([slot_c])}
    ]

    result = Recommendations.recommend(participants)

    assert result == [{slot_a, [1]}, {slot_b, [2]}, {slot_c, [3]}]
  end

  test "Lots of Common Times" do
    slot_a = {~D[2026-10-24], ~T[10:00:00]}
    slot_b = {~D[2026-10-24], ~T[11:00:00]}
    slot_c = {~D[2026-10-24], ~T[12:00:00]}
    slot_d = {~D[2026-10-24], ~T[13:00:00]}
    slot_e = {~D[2026-10-24], ~T[14:00:00]}

    participants = [
      %Participant{id: 1, availability: MapSet.new([slot_a, slot_b, slot_c, slot_d, slot_e])},
      %Participant{id: 2, availability: MapSet.new([slot_a, slot_b, slot_c, slot_d])},
      %Participant{id: 3, availability: MapSet.new([slot_a, slot_b, slot_c, slot_d])}
    ]

    result = Recommendations.recommend(participants)

    assert result == [{slot_a, [1, 2, 3]}, {slot_b, [1, 2, 3]}, {slot_c, [1, 2, 3]}]
  end
end
