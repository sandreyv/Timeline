# Timeline Assistant Bridge

Optional self-hosted HTTP bridge for the Timeline macOS assistant panel.

- Local service: `127.0.0.1:8789`
- Example public route: `https://timeline-assistant.example.com`
- API: `GET /health`, `POST /v1/chat`
- Auth header: `X-Timeline-Assistant-Token` (required unless `TIMELINE_ASSISTANT_ALLOW_UNAUTHENTICATED=1` is set explicitly for local testing)

The bridge runs Codex CLI in ephemeral read-only mode and returns normalized JSON proposals for the macOS app. It never modifies `timeline.json` directly — every change is reviewed and confirmed inside Timeline.

## Configuration

Create `/opt/timeline-assistant/.env`:

```sh
TIMELINE_ASSISTANT_TOKEN=replace-with-a-strong-random-token
TIMELINE_ASSISTANT_HOST=127.0.0.1
TIMELINE_ASSISTANT_PORT=8789
CODEX_BRIDGE_BIN=/usr/bin/codex
CODEX_BRIDGE_WORKDIR=/opt/timeline-assistant
CODEX_BRIDGE_MODEL=gpt-5.4
```

Then run `Bridge/start-timeline-assistant.sh`, or install the sample `systemd` unit (`Bridge/timeline-assistant.service`) behind `nginx` (`Bridge/nginx-timeline-assistant.conf`).
