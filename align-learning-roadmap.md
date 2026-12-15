# Align Learning Roadmap

This roadmap describes what you need to learn to build Align independently. You do not need to learn all of Elixir or become a full-stack expert first. Focus on the concepts below in order, and keep the application runnable at every stage.

## 1. Learn enough Elixir to model the problem

Start with Elixir's core language.

Learn:

- modules and functions;
- function arguments and return values;
- pattern matching;
- atoms, tuples, lists, maps, and keyword lists;
- structs;
- `case`, `cond`, and `with`;
- immutable data updates;
- `Enum`;
- `Map`;
- `MapSet`;
- `iex`.

You should be able to write something like:

```elixir
participant = %{
  id: "abc",
  name: "Maya",
  availability: MapSet.new(["mon-09:00", "mon-09:30"])
}
```

Then update it by returning a new value rather than mutating the old one.

### You are ready to continue when

You can explain:

- the difference between a list, map, tuple, and struct;
- how pattern matching extracts values;
- why updating a map creates a new value;
- how to transform a collection with `Enum.map`, `Enum.filter`, and `Enum.reduce`;
- how to use `MapSet` to represent selected time slots.

Do not spend time learning advanced macros, metaprogramming, or sophisticated functional techniques yet.

## 2. Learn testing before building the application

Learn ExUnit early. Testing will be your substitute for constantly asking someone whether the code is correct.

Learn:

- `test` blocks;
- assertions;
- setup;
- testing functions with exact inputs and outputs;
- testing error tuples such as `{:ok, value}` and `{:error, reason}`;
- how to run one test file or one test by line.

Your first meaningful implementation should be the recommendation engine, not the UI.

For example:

```elixir
test "ranks windows by number of available participants" do
  assert Recommendations.rank(participants, 90) == expected_results
end
```

### You are ready to continue when

You can write a test before or alongside a function and use the failure message to guide your implementation.

## 3. Build the pure scheduling engine

This is the most important part to understand independently.

Represent availability as normalized 30-minute slots:

```text
Monday 9:00
Monday 9:30
Monday 10:00
```

Then learn how to:

1. count availability for every slot;
2. find contiguous slots;
3. group slots into possible meeting windows;
4. discard windows shorter than the requested duration;
5. score each window;
6. sort ties deterministically.

Decide and document the exact ranking rule. For example:

1. prefer windows where more participants are available;
2. then prefer earlier days;
3. then prefer earlier start times.

The recommendation module should not know anything about Phoenix, LiveView, sockets, processes, HTML, or PubSub. It should be ordinary Elixir functions.

### You are ready to continue when

You have tests for:

- one participant;
- everyone available;
- no common time;
- multiple equally good windows;
- availability that is too short;
- a participant joining or leaving a possible window.

If you understand this module, you understand the functional-programming heart of the project.

## 4. Learn OTP by building one room process

Next learn how Elixir processes hold state.

Focus on:

- `GenServer`;
- `start_link`;
- `init`;
- `handle_call`;
- `handle_cast`;
- process state;
- process names;
- returning updated state;
- synchronous versus asynchronous messages.

A room process should own one room's state:

```text
title
duration
status
host
participants
availability
confirmed_time
```

The important mental model is:

```text
request → GenServer → validate → create new state → return result
```

The process does not mutate a room. It receives the old state and returns a new state.

Start with commands such as:

- join participant;
- toggle availability;
- get room state;
- confirm meeting time.

Keep the scheduling engine separate. The GenServer should call the pure recommendation functions rather than contain the algorithm itself.

### You are ready to continue when

You can write tests that:

- start a room process;
- send it commands;
- inspect the returned state;
- reject invalid commands;
- prevent changes after confirmation;
- enforce that only the host can confirm.

You should understand why the server must enforce authorization even if the UI hides the confirmation button.

## 5. Learn supervision, Registry, and room lookup

Once one room works, learn how to manage many rooms.

Focus on:

- OTP supervision trees;
- `DynamicSupervisor`;
- `Registry`;
- application startup;
- child specifications;
- process failure and restart behavior.

The structure should be conceptually:

```text
Application
├── Registry
├── DynamicSupervisor
└── PubSub
```

When someone creates a room:

1. generate a room code;
2. start a room process;
3. register it under that code;
4. return the code to the browser.

When someone joins:

1. look up the code;
2. find the corresponding process;
3. return an error if it does not exist.

### You are ready to continue when

You can explain:

- how room codes map to processes;
- why each room needs its own process;
- how two rooms remain independent;
- what happens if a room process crashes;
- why supervision does not preserve in-memory data after a restart.

You do not need to learn distributed Erlang, clustering, or multi-node deployment for this project.

## 6. Learn enough Phoenix to understand the web boundary

Now learn how a Phoenix application connects a browser to your Elixir code.

Focus on:

- Phoenix project structure;
- routes;
- controllers versus LiveView;
- mounting a LiveView;
- assigns;
- rendering HEEx templates;
- forms;
- events;
- conditional rendering;
- lists and comprehensions in templates.

For Align, the most important LiveView concepts are:

- `mount/3`;
- `handle_event/3`;
- `handle_info/2`;
- assigns;
- `phx-submit`;
- `phx-click`;
- `phx-value-*`;
- `for` loops in templates.

The LiveView should coordinate browser interaction. It should not own the authoritative room state. The room GenServer does that.

A good separation is:

```text
LiveView:
  receive browser event
  call room process
  update displayed assigns

Room process:
  validate command
  update room state
  broadcast change

Scheduling module:
  calculate recommendations
```

### You are ready to continue when

You can build a basic page that:

- accepts a form;
- handles a submitted event;
- updates an assign;
- renders a list;
- conditionally shows content;
- displays validation errors.

Do not worry about making the interface beautiful yet.

## 7. Learn basic HTML/CSS for the timetable

You only need enough front-end knowledge to make the interface usable.

Learn:

- semantic forms and buttons;
- tables or CSS grid;
- classes based on state;
- responsive layout;
- horizontal scrolling;
- basic flexbox;
- basic colors, spacing, and typography.

The timetable is likely easiest to render as a CSS grid or table. Each cell needs to communicate:

- whether the current participant selected it;
- how many participants are available;
- whether the session is confirmed;
- whether the cell is clickable.

You do not need a frontend framework, advanced JavaScript, or drag selection until the rest of the project works.

### You are ready to continue when

You can make a grid where:

- clicking a cell sends an event;
- selected cells look different;
- cell intensity changes based on participant count;
- the layout remains usable on a narrow screen.

## 8. Learn Phoenix PubSub and real-time state flow

This is the feature that makes Align more than a normal form application.

Learn:

- PubSub topics;
- subscribing during LiveView mounting;
- broadcasting events;
- handling messages with `handle_info`;
- the difference between local display state and authoritative server state.

The flow should be:

```text
Browser A clicks a cell
        ↓
LiveView A calls the room GenServer
        ↓
GenServer validates and updates state
        ↓
GenServer broadcasts a room update
        ↓
LiveView A and LiveView B receive the update
        ↓
Both render the new state
```

The important design principle is:

> PubSub tells LiveViews that something changed. The room process remains the source of truth.

### You are ready to continue when

Two browser tabs can:

- join the same room;
- update availability independently;
- see each other's changes without refreshing;
- both observe the final confirmed meeting time.

Test this manually even if you also have automated tests.

## 9. Learn LiveView testing

After the main workflow works, learn how to test it without manually clicking everything.

Focus on:

- mounting a LiveView in tests;
- submitting forms;
- clicking elements;
- asserting rendered output;
- testing invalid input;
- testing host-only behavior;
- testing confirmation;
- testing updates from another process.

Your tests should cover the user-visible contract, not every implementation detail.

At minimum, test:

- creating a room;
- joining a room;
- toggling a cell;
- seeing recommendations;
- confirming as the host;
- rejecting confirmation from a non-host;
- showing the confirmed state.

## Suggested build order

1. Elixir data structures in `iex`;
2. pure recommendation functions;
3. ExUnit tests for recommendations;
4. one-room GenServer;
5. ExUnit tests for the room process;
6. `DynamicSupervisor` and `Registry`;
7. minimal landing page;
8. minimal room page;
9. availability grid;
10. recommendations in the UI;
11. PubSub synchronization;
12. confirmation flow;
13. validation and responsive styling;
14. README and final tests.

At every step, keep the application runnable.

## What you do not need to learn yet

Avoid getting distracted by:

- user accounts;
- authentication systems;
- databases;
- Ecto;
- deployment platforms;
- distributed Erlang;
- advanced JavaScript;
- React or another frontend framework;
- calendar integrations;
- `.ics` file generation;
- advanced CSS animation;
- production-grade security.

Those topics may matter in a real product, but they are outside the learning objective of this version.

## The independence test

You are ready to build without being “babied through” the project when you can answer these questions yourself:

- Where does the authoritative room state live?
- Why is the scheduling algorithm a pure module?
- What happens when two people update the same room?
- How does a room code find its process?
- Why do we need a supervisor?
- How does a second browser receive an update?
- Where is host authorization enforced?
- What happens to rooms when the application restarts?
- How would you write a test for an invalid command?
- How would you trace a click from the browser to the room state?

If you can answer those and read the relevant Elixir/Phoenix documentation, you will be able to build Align independently. The goal is not to memorize every API. The goal is to understand the architecture well enough to look up individual functions when needed.
