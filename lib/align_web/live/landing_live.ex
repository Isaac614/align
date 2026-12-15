defmodule AlignWeb.LandingLive do
  use Phoenix.LiveView
  alias Align.Rooms

  def mount(_params, _session, socket), do: {:ok, assign(socket, error: nil)}

  def handle_event("create", %{"title" => title}, socket) do
    with {:ok, code} <- Rooms.create_room(title, 60) do
      {:noreply, push_navigate(socket, to: "/sessions/#{code}?host=true")}
    else
      _ -> {:noreply, assign(socket, error: "Enter a title.")}
    end
  end

  def handle_event("join", %{"code" => code}, socket) do
    case Rooms.find_room(code) do
      {:ok, _} ->
        {:noreply, push_navigate(socket, to: "/sessions/#{String.upcase(String.trim(code))}")}

      _ ->
        {:noreply, assign(socket, error: "That room was not found.")}
    end
  end

  def render(assigns) do
    ~H"""
    <main class="landing">
      <link rel="stylesheet" href="/app.css" />
      <h1>Align</h1>
      <p>Find a time that works for everyone.</p>
      <%= if @error do %>
        <p class="error"><%= @error %></p>
      <% end %>
      <section class="card"><h2>Start a new room</h2><form phx-submit="create">
        <label for="session-title">Session title</label>
        <input id="session-title" name="title" required maxlength="120" autocomplete="off" placeholder="CS 350 Midterm Review" />
        <button type="submit">Create room</button></form></section>
      <section class="card"><h2>Join a room</h2><form phx-submit="join"><label>Room code <input name="code" required /></label><button type="submit">Join room</button></form></section>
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
end
