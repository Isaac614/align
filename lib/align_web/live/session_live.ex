defmodule AlignWeb.SessionLive do
  use Phoenix.LiveView
  alias Align.{Rooms, Scheduling.Recommendations}

  def mount(%{"code" => code} = params, _session, socket) do
    code = String.upcase(code)

    case Rooms.get_session(code) do
      {:ok, session} ->
        if connected?(socket), do: Phoenix.PubSub.subscribe(Align.PubSub, Rooms.topic(code))

        {:ok,
         assign(socket,
           session: session,
           code: code,
           participant_id: :erlang.unique_integer([:positive]),
           is_host: params["host"] == "true",
           name: "",
           error: nil
         )}

      _ ->
        {:ok, assign(socket, session: nil, code: code, error: "That room was not found.")}
    end
  end

  def handle_event("join", %{"name" => name}, socket) do
    case Rooms.join_room(
           socket.assigns.code,
           socket.assigns.participant_id,
           name,
           socket.assigns.is_host
         ) do
      {:ok, _} -> {:noreply, assign(socket, name: String.trim(name), error: nil) |> refresh()}
      {:error, reason} -> {:noreply, assign(socket, error: message(reason))}
    end
  end

  def handle_event("toggle", %{"date" => date, "time" => time}, socket) do
    with {:ok, date} <- Date.from_iso8601(date),
         {:ok, time} <- Time.from_iso8601(time <> ":00"),
         participant when not is_nil(participant) <-
           Map.get(socket.assigns.session.participants, socket.assigns.participant_id),
         available? <- not MapSet.member?(participant.availability, {date, time}),
         {:ok, _} <-
           Rooms.toggle_availability(
             socket.assigns.code,
             socket.assigns.participant_id,
             {date, time},
             available?
           ) do
      {:noreply, refresh(socket)}
    else
      nil -> {:noreply, assign(socket, error: "Join the room before marking availability.")}
      _ -> {:noreply, assign(socket, error: "That time could not be updated.")}
    end
  end

  def handle_event("confirm", %{"date" => date, "time" => time}, socket) do
    with {:ok, date} <- Date.from_iso8601(date),
         {:ok, time} <- Time.from_iso8601(time <> ":00"),
         {:ok, _} <-
           Rooms.confirm_window(socket.assigns.code, socket.assigns.participant_id, {date, time}) do
      {:noreply, refresh(socket)}
    else
      {:error, reason} -> {:noreply, assign(socket, error: message(reason))}
      _ -> {:noreply, assign(socket, error: "That recommendation is no longer available.")}
    end
  end

  def handle_info({:room_updated, session}, socket),
    do: {:noreply, assign(socket, session: session)}

  def handle_info(_, socket), do: {:noreply, socket}

  def render(%{session: nil} = assigns) do
    ~H"""
    <main class="landing"><link rel="stylesheet" href="/app.css" /><h1><%= @error %></h1><a href="/">Back to Align</a></main>
    """
  end

  def render(assigns) do
    ~H"""
    <main class="room">
      <link rel="stylesheet" href="/app.css" />
      <header>
          <div><a href="/">Align</a><h1><%= @session.title %></h1><p>One-hour availability</p></div>
        <strong>Room code: <%= @code %></strong>
      </header>
      <%= if @error do %>
        <p class="error"><%= @error %></p>
      <% end %>
      <%= if @session.status == :confirmed do %>
        <section class="confirmed">
          <span>CONFIRMED</span>
          <h2><%= format_window(@session.confirmed_window) %></h2>
          <p>The session time has been confirmed.</p>
          <p>Participants: <%= participant_names(@session) %></p>
        </section>
      <% else %>
        <%= if Map.has_key?(@session.participants, @participant_id) do %>
          <p>You are <%= if @session.participants[@participant_id].is_host, do: "the host", else: "a participant" %>.</p>
        <% else %>
          <form phx-submit="join">
            <label for="participant-name">Your name</label>
            <input id="participant-name" name="name" required maxlength="80" autocomplete="name" value={@name} />
            <button type="submit">Join room</button>
          </form>
        <% end %>
        <section class="grid">
          <h2>Mark times you can attend</h2>
          <div class="calendar">
            <div class="calendar-corner">Time</div>
            <%= for date <- days() do %>
              <div class="day-header">
                <strong><%= day_label(date) %></strong>
                <span><%= date_label(date) %></span>
              </div>
            <% end %>
            <%= for time <- times() do %>
              <div class="time-label"><%= time_label(time) %></div>
              <%= for date <- days() do %>
                <button type="button" class={cell_class(@session, @participant_id, date, time)} phx-click="toggle" phx-value-date={Date.to_iso8601(date)} phx-value-time={time_value(time)}>
                  <span><%= count_available(@session, date, time) %> available</span>
                </button>
              <% end %>
            <% end %>
          </div>
        </section>
        <section class="recommendations">
          <h2>Recommended times</h2>
          <%= for recommendation <- recommendations(@session) do %>
            <div class="recommendation">
              <span><%= format_window(recommendation.start, recommendation.end) %></span>
              <span><%= recommendation.available_count %> available</span>
              <%= if host?(@session, @participant_id) do %>
                <button phx-click="confirm" phx-value-date={Date.to_iso8601(elem(recommendation.start, 0))} phx-value-time={time_value(elem(recommendation.start, 1))}>Confirm</button>
              <% end %>
            </div>
          <% end %>
        </section>
      <% end %>
      <script src="/assets/phoenix.js"></script>
      <script src="/assets/phoenix_live_view.js"></script>
      <script>
        const liveSocket = new LiveView.LiveSocket("/live", Phoenix.Socket)
        liveSocket.connect()
        window.liveSocket = liveSocket
      </script>
    </main>
    """
  end

  defp refresh(socket) do
    case Rooms.get_session(socket.assigns.code) do
      {:ok, session} -> assign(socket, session: session)
      _ -> socket
    end
  end

  defp recommendations(session),
    do:
      Recommendations.recommend(Map.values(session.participants), 60)
      |> Enum.map(fn
        %{start: _, end: _, participant_ids: _, available_count: _} = recommendation ->
          recommendation

        {{date, time} = start, ids} ->
          %{
            start: start,
            end: {date, Time.add(time, session.duration_minutes, :minute)},
            participant_ids: ids,
            available_count: length(ids)
          }
      end)

  defp days do
    today = local_today()
    Enum.to_list(Date.range(today, Date.add(today, 4)))
  end

  defp local_today do
    {{year, month, day}, _time} = :calendar.local_time()
    Date.new!(year, month, day)
  end

  defp times, do: Enum.map(8..18, &Time.new!(&1, 0, 0))

  defp count_available(session, date, time),
    do:
      Enum.count(session.participants, fn {_id, p} ->
        MapSet.member?(p.availability, {date, time})
      end)

  defp cell_class(session, id, date, time),
    do:
      if(
        Map.has_key?(session.participants, id) and
          MapSet.member?(session.participants[id].availability, {date, time}),
        do: "slot selected",
        else: "slot"
      )

  defp host?(session, id),
    do: Map.has_key?(session.participants, id) and session.participants[id].is_host

  defp time_value(time),
    do: time |> Time.to_string() |> String.slice(0, 5)

  defp time_label(time), do: Calendar.strftime(time, "%-I:%M %p")

  defp day_label(date), do: Calendar.strftime(date, "%A")

  defp date_label(date), do: Calendar.strftime(date, "%b %-d")

  defp format_window({date, time}),
    do: Calendar.strftime(date, "%A, %B %-d") <> " • " <> time_label(time)

  defp format_window({date, start_time}, {_date, end_time}),
    do:
      Calendar.strftime(date, "%A, %B %-d") <>
        " • " <> time_label(start_time) <> "–" <> time_label(end_time)

  defp participant_names(session),
    do: session.participants |> Map.values() |> Enum.map(& &1.name) |> Enum.join(", ")

  defp message(:not_host), do: "Only the host can confirm a time."
  defp message(:already_confirmed), do: "This room is already confirmed."
  defp message(:invalid_window), do: "Choose one of the recommended windows."
  defp message(:room_not_found), do: "That room was not found."
  defp message(_), do: "That action could not be completed."
end
