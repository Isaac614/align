# Align

Align is a small Phoenix LiveView app for finding a meeting time that works for a group.

## Run it

```sh
mix deps.get
mix phx.server
```

Open http://localhost:4000. Enter a title, click **Create room**, and Align will create a supervised room and take you to its room-code URL. Enter your name to join as host, then open the same URL in another tab and join with a second name. Click the one-hour calendar cells to mark availability. Changes are broadcast to every connected room view. Only the host can confirm a recommendation.

## Design

Each room is an independently supervised `GenServer` registered by room code. `Align.Scheduling.Recommendations` is pure Elixir and ranks contiguous 30-minute windows. `Align.Rooms` publishes the updated immutable session through Phoenix PubSub after successful state changes. LiveViews own presentation state only.

Room data is intentionally in memory. A process restart or application restart loses that room; OTP supervision protects other rooms but does not persist failed state. Authentication is temporary browser identity, so this prototype is intended for a single-node demonstration rather than production security.

Run the automated tests with `mix test`.
