# Align Implementation Plan

## 1. Project summary

Align is a small, real-time web application that helps a group of students agree on a meeting time without a long group-chat conversation.

The project focuses on one complete workflow:

1. One student creates a study session and chooses its duration.
2. Align shows the host a short room code to share with classmates.
3. Each participant enters a display name and marks the times they are available.
4. Everyone sees the group’s availability update immediately as people make changes.
5. Align calculates and ranks the best meeting windows.
6. The host confirms one of the recommendations.
7. Everyone sees the confirmed meeting details.

The required version does not include user accounts, a database, messaging, or a full calendar system. Session data is intentionally held in memory so the project can focus on Elixir, OTP, functional programming, and real-time behavior.

The project’s specific value is not merely that it replaces an availability poll. It connects three steps that are often separated:

> collect availability → recommend a time → turn the decision into a confirmed plan

This makes the project focused enough for a class assignment while still addressing a recognizable coordination problem.

## 2. What the user experiences

### Creating a session

The host visits the landing page and enters a display name. After choosing “Start a new room,” the room setup form asks for:

- a session title, such as “CS 350 Midterm Review”;
- the desired meeting duration, such as 90 minutes;
- a planning date range or a small set of days to consider.

Align creates a short room code, such as `CS350`, and displays the room page. The page can also show an optional URL such as `/sessions/CS350`, but sharing the URL is not required.

The host is identified as the host for that browser session. No account or password is required for the prototype.

### Joining a session

Other students visit the landing page, enter a display name and room code, and join the room. The room page shows the session title, duration, participant names, and the availability grid. A shared room URL remains a convenient optional shortcut.

The prototype may use a temporary browser/session token to recognize a participant during that browser session. It does not need permanent identity management.

### Marking availability

The main interface is a timetable. Days appear as columns and 30-minute blocks appear as rows. A participant clicks cells to mark them available. Clicking an already-selected cell removes that availability.

The first version should use individual cell clicks. Dragging across cells is optional and should only be added after the basic interaction works.

The grid communicates two kinds of information:

- the current participant’s own availability;
- the number of participants available during each time block.

When another participant changes their availability, the grid updates in the other browsers without a page refresh.

### Viewing recommendations

Below or beside the grid, the application displays the highest-ranking meeting windows. Each recommendation includes:

- the start and end time;
- the number of available participants;
- optionally, the names of the participants who are available.

The ranking should prefer windows with more attendees. If multiple windows have the same number of attendees, the application should use a deterministic tie-breaker, such as the earliest start time.

The user should be able to understand why a recommendation was selected without seeing implementation details.

### Confirming a time

The host can select a recommendation and click “Confirm time.” The server validates that the request comes from the host and changes the session from `:scheduling` to `:confirmed`.

All connected participants then see the confirmed meeting time. The availability grid may become read-only, or the interface may clearly indicate that scheduling is complete.

## 3. High-level architecture

The application has four main layers.

```text
Browser
  ↓ WebSocket events and rendered HTML
Phoenix LiveView
  ↓ commands and subscriptions
Session process for one room
  ↓ pure data transformation
Scheduling functions
```

### Browser and LiveView interface

The browser renders the landing page and timetable and sends events such as:

- `create_session`;
- `join_session`;
- `toggle_availability`;
- `confirm_time`.

Phoenix LiveView keeps a server-side process associated with the browser connection. It receives events, calls the application layer, and sends updated HTML back over the WebSocket. This avoids building a separate JavaScript frontend and keeps most of the application in Elixir.

The LiveView should not contain the authoritative session state. It is responsible for presentation, user interaction, and subscribing to updates.

### Session coordinator

Each active room is represented by one `GenServer` process. The process owns the current immutable state for that room:

- session title and duration;
- session status;
- participants;
- each participant’s availability;
- the confirmed time, if one exists.

Commands from LiveView are sent to this process. Since one process handles one room’s state changes sequentially, conflicting updates are handled in a predictable way.

The `GenServer` returns new state rather than mutating existing state. This demonstrates the functional model while also demonstrating how Elixir processes can safely own state.

### Room supervision and lookup

A `DynamicSupervisor` starts and monitors session processes as rooms are created. A `Registry` maps a room code to the corresponding process identifier.

When a user joins a room:

1. the application looks up the room code in the Registry;
2. if the room exists, it uses the existing process;
3. if the room does not exist, it returns a useful “room not found” error;
4. the LiveView subscribes to updates for that room.

The supervisor prevents a crashed room process from bringing down unrelated rooms. Because the required version is in-memory, a crashed or restarted room can lose its state. This limitation should be documented rather than hidden.

### PubSub updates

Phoenix PubSub distributes room updates to every LiveView currently connected to that room. A typical update flow is:

1. Participant A clicks a timetable cell.
2. Participant A’s LiveView sends the event to the room’s `GenServer`.
3. The `GenServer` validates the participant and creates a new room state.
4. The `GenServer` broadcasts a room update on a topic such as `session:<room_code>`.
5. Every subscribed LiveView receives the update and re-renders its display.

The session process remains the source of truth. PubSub is only the delivery mechanism for notifying connected clients.

The component relationships are also illustrated in [the Align architecture diagram](align_architecture_diagram.svg).

## 4. UI wireframe

The interface should prioritize a clear scheduling workflow over visual complexity. The landing-page wireframe is available here:

[Open the Align landing-page wireframe](align_landing_wireframe.svg)

![Align landing-page wireframe](align_landing_wireframe.svg)

The main room wireframe is available here:

[Open the Align UI wireframe](align_wireframe.svg)

![Align UI wireframe](align_wireframe.svg)

The read-only confirmed-session wireframe is available here:

[Open the Align confirmation wireframe](align_confirmation_wireframe.svg)

![Align confirmation wireframe](align_confirmation_wireframe.svg)

The following compact version is included as a text reference for the main room page:

```text
┌──────────────────────────────────────────────────────────────────────────────┐
│ Align / CS 350 Midterm Review                              Room code: CS350 │
│ 90-minute session • 4 participants                                           │
├──────────────────────────────────────────────────────────────────────────────┤
│                                                                              │
│ Your name: [ Isaac                         ]  You are: HOST                  │
│                                                                              │
│ Mark the times you can attend. Click a cell to select or clear it.           │
│                                                                              │
│        Monday       Tuesday      Wednesday     Thursday       Friday         │
│  8:00  [    ]       [    ]        [  2  ]       [    ]        [  1  ]        │
│  8:30  [  1 ]       [    ]        [  2  ]       [    ]        [  1  ]        │
│  9:00  [  2 ]       [  1 ]        [  2  ]       [  1 ]        [    ]        │
│  9:30  [  2 ]       [  1 ]        [  2  ]       [  1 ]        [    ]        │
│ 10:00  [  1 ]       [  1 ]        [    ]       [  1 ]        [    ]        │
│                                                                              │
│ Legend: [  ] nobody   [ 1 ] one person   [ 2 ] two people   [ 3 ] everyone  │
│                                                                              │
├─────────────────────────────────────┬────────────────────────────────────────┤
│ Recommended times                   │ Participants                           │
│                                     │                                        │
│ 1. Wed 9:00–10:30   4 available     │ ● Isaac (you) — host                  │
│ 2. Mon 9:00–10:30   3 available     │ ● Maya                                  │
│ 3. Thu 9:00–10:30   3 available     │ ● Jordan                                │
│                                     │ ● Sam                                   │
│ [ Confirm selected time ]            │                                        │
└─────────────────────────────────────┴────────────────────────────────────────┘
```

On a narrow screen, the participant panel should move below the timetable, and the timetable may scroll horizontally. The important visual cues are:

- selected cells should look different from unselected cells;
- cell intensity should communicate the number of available participants;
- recommendations should be visible without making users interpret the entire grid;
- the host action should be clearly distinct from ordinary availability actions.

After confirmation, the main content should become a simpler read-only summary:

```text
┌──────────────────────────────────────────────────────────────┐
│ CS 350 Midterm Review                         CONFIRMED      │
├──────────────────────────────────────────────────────────────┤
│                                                              │
│ Wednesday, October 28 • 9:00–10:30 AM                       │
│ 4 participants available                                     │
│                                                              │
│ The session time has been confirmed.                         │
│                                                              │
│ Participants: Isaac, Maya, Jordan, Sam                      │
│                                                              │
│                         [ Back to availability ]             │
└──────────────────────────────────────────────────────────────┘
```

The “Back to availability” control is optional. If it is not implemented, the interface should simply remain read-only after confirmation.

### Pure scheduling module

The scheduling module should be ordinary Elixir functions with no process, socket, or web-framework dependencies.

It receives participant availability and a meeting duration, then returns ranked candidate windows. The same input should always produce the same output. This makes the module easy to reason about and test with ExUnit.

The algorithm can represent availability as a set of normalized 30-minute slots. It should:

1. count how many participants are available for each slot;
2. find contiguous runs long enough for the requested duration;
3. score each possible window;
4. sort the results using a documented ranking rule.

## 5. Suggested project structure

The exact module names can change, but the boundaries should remain similar:

```text
lib/
  align/
    session.ex              # Data structure for a room
    participant.ex          # Data structure for a participant
    session_server.ex       # GenServer owning one room
    session_registry.ex     # Room lookup and creation
    scheduling/
      recommendations.ex   # Pure availability/ranking functions
  align_web/
    live/
      landing_live.ex      # Landing page and room create/join events
      session_live.ex       # Room page and user events
```

The project does not need a large number of abstractions. The purpose of this structure is to keep pure calculations, process state, and web concerns separate.

The initial repository structure has been created to match this design:

```text
lib/
  align/
    session.ex
    participant.ex
    session_server.ex
    session_registry.ex
    scheduling/
      recommendations.ex
  align_web/
    live/
      landing_live.ex
      session_live.ex
```

These files currently contain minimal module stubs. Implementation should proceed in the order described below rather than filling in every file at once.

## 6. Build plan

The order below is designed for approximately six weeks at 2–3 hours per week. Each stage should end with something that runs or can be tested. Do not move on while the previous stage is only partially understood.

### Stage 1: Define the smallest domain model

**What to build**

Define the data needed for one room and one participant. Keep the first version small:

- session title;
- meeting duration;
- status;
- participant name and identifier;
- availability set;
- confirmed time.

Do not add agenda items, location, calendar export, or completed sessions yet.

**What to learn**

- Elixir modules and functions;
- structs and default values;
- maps and `MapSet`;
- immutable data updates;
- atoms and pattern matching.

**Completion check**

You can create sample structs in `iex`, update them without mutation, and explain which values are copied into a new state.

### Stage 2: Build the pure recommendation engine first

**What to build**

Create functions that accept participant availability and a duration and return sorted recommendations.

Test cases should include:

- a single participant;
- all participants available for one complete window;
- no common window;
- multiple windows with a tie;
- a participant available for only part of a longer meeting.

**What to learn**

- `Enum.map`, `filter`, `reduce`, and `sort_by`;
- transforming collections into maps or sets;
- composing small pure functions;
- writing ExUnit tests;
- designing deterministic results.

**Completion check**

The recommendation tests pass without starting Phoenix, a GenServer, or a browser.

This is the most important functional-programming portion of the project. Keep it independent from the UI.

### Stage 3: Turn one room into an OTP process

**What to build**

Implement a `SessionServer` with commands for:

- joining a room;
- toggling availability;
- retrieving current room state;
- confirming a recommended window.

The server should reject invalid operations, such as confirming a nonexistent window or changing availability after confirmation.

**What to learn**

- `GenServer.start_link`;
- `handle_call` versus `handle_cast`;
- process state and return values;
- supervision concepts;
- process names and message passing.

Use synchronous calls for operations where the caller needs a result or validation error. A broadcast notification can happen after the state transition succeeds.

**Completion check**

ExUnit tests can start a room process, issue commands, inspect the resulting state, and verify invalid commands return useful errors.

### Stage 4: Add room lifecycle management

**What to build**

Add:

- a `DynamicSupervisor` for active rooms;
- a `Registry` for mapping room codes to processes;
- one application-level function for finding or creating a room.

Make room creation explicit. Entering an unknown room code should show a useful “room not found” message rather than silently creating an arbitrary room.

**What to learn**

- application supervision trees;
- `DynamicSupervisor.start_child`;
- `Registry`;
- handling startup races and duplicate room codes;
- child process shutdown behavior.

**Completion check**

Two different room codes resolve to two independent processes, and a test can confirm that changing one room does not change the other.

### Stage 5: Build the LiveView room page

**What to build**

Create the smallest usable interface:

- a landing page with a display-name field;
- a form to create a room and receive a room code;
- a form to join an existing room by code;
- an optional room URL for convenience;
- a grid of days and 30-minute slots;
- a way to toggle cells;
- a recommendation list;
- a host-only confirmation button.

Use plain CSS or the minimal Tailwind styling needed to make the grid readable. Visual polish is secondary to a clear interaction.

**What to learn**

- Phoenix project structure;
- routes and LiveView mounting;
- LiveView assigns;
- `handle_event`;
- rendering lists and conditional UI;
- forms and basic validation.

**Completion check**

A single browser can create a room, join it by code, mark availability, and see recommendations.

### Stage 6: Add real-time synchronization

**What to build**

Subscribe each room LiveView to its room topic. After a successful state change, publish the updated room state or a room-changed event. Every connected LiveView should refresh its local assigns.

**What to learn**

- Phoenix PubSub topics;
- `Phoenix.PubSub.subscribe`;
- `handle_info` in LiveView;
- the difference between local LiveView state and authoritative process state;
- avoiding duplicate or stale updates.

**Completion check**

Two browser tabs can join the same room. A change in one tab appears in the other without refreshing.

### Stage 7: Add validation, tests, and project polish

**What to build**

Add the minimum quality work needed for a convincing project:

- reject blank participant names;
- prevent non-host confirmation;
- prevent changes after confirmation;
- handle missing rooms;
- handle no available recommendation;
- make the timetable understandable on a narrow screen;
- add LiveView tests for the main user flow.

**What to learn**

- testing LiveView events and rendered output;
- testing PubSub-driven behavior;
- boundary validation;
- writing a concise README;
- explaining supervision and state ownership.

**Completion check**

The project can be demonstrated from a clean checkout using documented commands, and the core tests pass with `mix test`.

## 7. Testing strategy

Testing should follow the architecture.

### Pure-function tests

Test the recommendation module with small, exact inputs and outputs. These tests should be fast and should not depend on a running server.

### GenServer tests

Test that the session process:

- adds participants;
- toggles slots;
- returns updated state;
- rejects invalid actions;
- enforces host-only confirmation;
- prevents changes after confirmation.

### Lifecycle tests

Test that rooms can be started, found by room code, and kept separate from one another.

### LiveView tests

Test the most important user-visible behavior:

- a participant can create or join by room code;
- clicking a slot changes the rendered state;
- recommendations appear;
- the host can confirm a time;
- a second connected view receives an update.

Manual testing should still include two actual browser tabs because it demonstrates the project’s most visible feature: real-time collaboration.

## 8. Scope boundaries and stretch goals

### Required scope

- one server instance;
- in-memory room state;
- temporary participant identity;
- availability grid;
- pure ranked recommendations;
- real-time updates;
- host confirmation;
- tests and documentation.

### Stretch goals, in this order

1. Add a short agenda with collaboratively managed checklist items.
2. Add a meeting location or video-link field.
3. Add drag-to-select timetable cells.
4. Generate an `.ics` file.
5. Add persistence using SQLite, ETS snapshots, or a database.

Do not begin a stretch goal until the required scope works end to end.

The `.ics` feature is deliberately last because calendar correctness introduces time zones, formatting rules, escaping, and date semantics that are not central to the Elixir learning objective.

## 9. Important limitations and design decisions

### In-memory state

Rooms disappear when the application restarts or is redeployed. This is acceptable for the prototype and keeps the project focused, but it means the application should be described as a temporary coordination tool rather than a persistent service.

### Authentication

The required version does not need accounts. A participant identifier can be generated when a person joins and stored in the browser session. This is sufficient for a classroom demonstration but is not strong security.

### Authorization

The host role must be checked by the server-side session process, not only hidden in the UI. A user should not be able to become host simply by constructing a browser event manually.

### Fault tolerance

OTP supervision protects other rooms from a room process failure. It does not preserve the failed room’s in-memory state. The README should explain this distinction.

### Single-node deployment

The project should be tested and demonstrated as one application instance. Multi-node clustering is outside the scope of this project.

## 10. Definition of done

The project is complete when a reviewer can:

1. start the application using the README instructions;
2. create a session in one browser;
3. join it from a second browser or tab;
4. mark availability in both browsers;
5. see synchronized updates;
6. see ranked recommendations;
7. confirm a time as the host;
8. observe the confirmed state in both browsers;
9. run the automated tests;
10. understand from the documentation how LiveView, PubSub, the room `GenServer`, supervision, and the pure scheduling functions interact.

## 11. How to present the project

The strongest presentation is a short live demonstration followed by the architecture explanation:

1. Create a room and note the displayed room code.
2. Join it from a second tab using the room code and another name.
3. Mark overlapping and non-overlapping availability.
4. Show the ranked recommendation changing as availability changes.
5. Confirm a time and show both tabs transition together.
6. Explain that the recommendation logic is pure and that each room is an independently supervised process.

This demonstrates a real user problem, a complete workflow, and the Elixir concepts the project is intended to teach.
