<p align="center">
  <img src="Resources/TimelineIcon.png" alt="Timeline icon" width="96" height="96">
</p>

<h1 align="center">Timeline</h1>

<p align="center">
  A local-first native macOS task manager that turns goals, projects, and tasks into one continuous horizontal timeline.
</p>

<p align="center">
  macOS 13+ &middot; Swift 6 &middot; SwiftUI &middot; Zero third-party dependencies &middot; MIT License
</p>

---

<p align="center">
  <img alt="Timeline overview showing the horizontal life axis, areas, projects, dated spans, and undated sidebar" src="Docs/screenshots/timeline-overview.png">
</p>

<p align="center">
  <img alt="Timeline close-up week view with tasks, subtasks, cluster pill, and per-project progress counters" src="Docs/screenshots/timeline-detail.png">
</p>

## Why Timeline

Most task managers separate your goals into flat lists ("Today", "Upcoming", "Logbook") that hide how far away your real deadlines actually are.

Timeline puts everything onto one continuous, zoomable axis:

- **One shared horizon** across all work, a single area, or a single project — zoom smoothly from multi-year spans down to individual days.
- **Open dated tasks define the active horizon** — completed work never stretches the future boundary, and undated items stay in a dedicated `NoDate` shelf without inventing fake dates.
- **Semantic zoom & automatic clustering** — far zoom surfaces high-level area and project spans; close zoom reveals individual tasks and subtasks; dense date clusters fold into clickable pills that zoom straight in.
- **Hierarchy with visual weight** — organize work into Areas, Projects, Tasks, and one level of Subtasks (with inline checklists), where subtask volume increases visual weight on the axis.
- **100% local JSON storage** — all tasks live in a human-readable JSON file on disk, with automatic backup creation if an unreadable file is ever encountered.

## Features

- **Infinite Horizontal Axis Canvas** with trackpad panning, mouse-wheel panning, pinch-to-zoom anchored on the cursor, and drag-to-pan.
- **Four Display Levels** (`Areas`, `Projects`, `Tasks`, `Subtasks`) plus instant **Jump to Today** and **Fit Active Tasks** controls.
- **Scope Filtering** via the collapsible sidebar or top scope chips (`All`, any Area, or any Project), with live progress rings and open-task counters.
- **Task & Checklist Editor** supporting start/due date validation, comma-separated tags, inline checklist or numbered subtasks, and unsaved draft recovery.
- **Optional Codex Assistant Side Panel** (collapsible, off by default) that sends a read-only snapshot of the current scope to a self-hosted bridge and presents structured change proposals for explicit per-item review before anything touches your data.

## Optional Codex Assistant Bridge

Timeline works completely offline out of the box. If you want AI-assisted goal decomposition, the `Bridge/` directory includes a lightweight Python HTTP bridge that wraps Codex CLI in ephemeral read-only mode:

- Endpoints: `GET /health` and `POST /v1/chat`
- Authentication: `X-Timeline-Assistant-Token` stored securely in macOS Keychain (the bridge fails closed unless a token is configured)
- Safety boundary: the assistant never edits `timeline.json` directly — every suggested area, project, or task change must be reviewed and confirmed inside the app

See [Bridge/README.md](Bridge/README.md) for deployment instructions, sample `systemd` service, and `nginx` reverse-proxy configuration.

## Requirements

- **macOS 13.0 (Ventura)** or later
- **Swift 6.0+** (Xcode or Apple Command Line Tools)

## Build & Run

Clone the repository and build the app bundle:

```bash
git clone https://github.com/sandreyv/Timeline.git
cd Timeline

# Build and launch build/Timeline.app
Scripts/build_and_run.sh
```

To build a release `.app` bundle or install it directly into `/Applications`:

```bash
# Build release bundle at build/Timeline.app
Scripts/package_app.sh

# Build and install to /Applications/Timeline.app
Scripts/package_app.sh --install
```

You can also run directly with Swift Package Manager:

```bash
swift run Timeline
```

## Running Tests

```bash
# Run the Swift Testing suite (TimelineCoreTests)
Scripts/run_tests.sh

# Run standalone core verification checks
swift run TimelineCoreChecks
```

## Data Storage

Timeline stores all workspace data locally as formatted ISO-8601 JSON:

- Tasks, projects, and areas: `~/Library/Application Support/Timeline/timeline.json`
- Optional assistant chat history: `~/Library/Application Support/Timeline/assistant_threads.json`
- Optional assistant bridge token: macOS Keychain (`TimelineAssistant` / `bridge-token`)

## Project Structure

```text
Timeline/
├── Package.swift
├── LICENSE
├── README.md
├── Bridge/
│   ├── README.md
│   ├── timeline_assistant_bridge.py   # Optional self-hosted Codex assistant bridge
│   ├── start-timeline-assistant.sh
│   ├── timeline-assistant.service
│   └── nginx-timeline-assistant.conf
├── Docs/
│   └── screenshots/
├── Resources/
│   ├── Info.plist
│   ├── TimelineIcon.icns
│   └── TimelineIcon.png
├── Scripts/
│   ├── build_and_run.sh               # Build and launch build/Timeline.app
│   ├── package_app.sh                 # Release build, bundle, code-sign, optional --install
│   └── run_tests.sh                   # Run Swift Testing suite (handles CLT SDK selection)
├── Sources/
│   ├── TimelineCore/                  # Models, JSON store, projection, layout engine, proposals
│   ├── Timeline/                      # Native SwiftUI macOS app & assistant UI
│   └── TimelineCoreChecks/            # Standalone core verification CLI
└── Tests/
    └── TimelineCoreTests/             # Swift Testing unit & regression suite
```

## License

Timeline is released under the [MIT License](LICENSE).
