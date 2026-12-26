#!/usr/bin/env python3
from __future__ import annotations

import hmac
import json
import os
import re
import subprocess
import tempfile
import uuid
from datetime import datetime, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from typing import Any


MAX_BODY_BYTES = int(os.environ.get("TIMELINE_ASSISTANT_MAX_BODY_BYTES", "2000000"))
MAX_PROMPT_JSON_CHARS = int(os.environ.get("TIMELINE_ASSISTANT_MAX_PROMPT_JSON_CHARS", "70000"))
VALID_OPERATION_KINDS = {"createArea", "createProject", "createTask", "updateTask"}
UUID_FIELDS = ("targetID", "areaID", "projectID", "parentTaskID")


def utc_now() -> str:
    return datetime.now(timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z")


def normalize_date(value: Any) -> Any:
    if not isinstance(value, str):
        return value
    text = value.strip()
    if re.fullmatch(r"\d{4}-\d{2}-\d{2}", text):
        return f"{text}T00:00:00Z"
    if re.fullmatch(r"\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}", text):
        return f"{text}Z"
    match = re.fullmatch(r"(\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2})\.\d+(Z|[+-]\d{2}:\d{2})", text)
    if match:
        return f"{match.group(1)}{match.group(2)}"
    return text


def is_valid_uuid(value: Any) -> bool:
    if not isinstance(value, str):
        return False
    try:
        uuid.UUID(value.strip())
        return True
    except ValueError:
        return False


def trim_request_for_prompt(request: dict[str, Any]) -> dict[str, Any]:
    snapshot = request.get("snapshot") if isinstance(request.get("snapshot"), dict) else {}
    history = request.get("history") if isinstance(request.get("history"), list) else []
    trimmed = {
        "threadID": request.get("threadID"),
        "message": request.get("message"),
        "history": history[-12:],
        "snapshot": {
            "generatedAt": snapshot.get("generatedAt"),
            "scope": snapshot.get("scope"),
            "displayLevel": snapshot.get("displayLevel"),
            "visibleStartDate": snapshot.get("visibleStartDate"),
            "visibleEndDate": snapshot.get("visibleEndDate"),
            "activeStartDate": snapshot.get("activeStartDate"),
            "activeEndDate": snapshot.get("activeEndDate"),
            "areas": snapshot.get("areas", []),
            "projects": snapshot.get("projects", []),
            "tasks": snapshot.get("tasks", []),
        },
    }
    encoded = json.dumps(trimmed, ensure_ascii=False, indent=2)
    if len(encoded) <= MAX_PROMPT_JSON_CHARS:
        return trimmed

    tasks = trimmed["snapshot"].get("tasks", [])
    if isinstance(tasks, list):
        trimmed["snapshot"]["tasks"] = tasks[:250]
        trimmed["snapshot"]["truncated"] = True
        trimmed["snapshot"]["originalTaskCount"] = len(tasks)
    return trimmed


def build_prompt(request: dict[str, Any]) -> str:
    prompt_json = json.dumps(trim_request_for_prompt(request), ensure_ascii=False, indent=2)
    return f"""You are the Codex assistant inside the native macOS app Timeline.

Timeline is a local-first task manager with one shared horizontal time axis. The user is currently looking at a specific scope (all work, one area, or one project). You are given a snapshot of that scope: areas, projects, tasks, visible date range, and display level.

Your responsibilities:
- reply in the same language as the user's message;
- help break goals down into areas, projects, tasks, and one level of subtasks;
- suggest dates only when they follow logically from the request or serve as a clear working estimate;
- never delete or complete tasks;
- never claim you already edited Timeline: changes are applied only when the user reviews and confirms them.

Return only valid JSON with no Markdown fences and no surrounding prose:
{{
  "message": {{
    "id": "uuid",
    "role": "assistant",
    "text": "concise, practical response for the user",
    "createdAt": "{utc_now()}"
  }},
  "proposals": [
    {{
      "id": "uuid-or-short-id",
      "title": "short title for this batch of changes",
      "summary": "summary of what will be added or updated",
      "operations": [
        {{
          "id": "stable-operation-id",
          "kind": "createArea|createProject|createTask|updateTask",
          "tempID": "temporary-id-for-new-entity",
          "areaID": "existing-area-uuid",
          "areaTempID": "temporary-area-id",
          "projectID": "existing-project-uuid",
          "projectTempID": "temporary-project-id",
          "parentTaskID": "existing-parent-task-uuid",
          "parentTaskTempID": "temporary-parent-task-id",
          "targetID": "existing-task-uuid-for-updateTask",
          "name": "area name",
          "title": "project or task title",
          "notes": "optional notes",
          "symbolName": "SF Symbol for area, optional",
          "colorHex": "#4D8BFF",
          "startDate": "YYYY-MM-DDT00:00:00Z",
          "dueDate": "YYYY-MM-DDT00:00:00Z",
          "tags": ["optional"]
        }}
      ]
    }}
  ],
  "warnings": []
}}

Proposal rules:
- If the user is only asking for advice, return an empty proposals array.
- Use createArea for a new area.
- Use createProject for a new project and specify areaID or areaTempID.
- Use createTask for a new task or subtask and specify projectID or projectTempID.
- For a subtask, specify parentTaskID or parentTaskTempID (maximum nesting depth is one level).
- For updateTask, specify targetID; do not use updateTask to delete or complete tasks.
- Never invent UUIDs for existing entities; use only IDs present in snapshot.
- For entities created in the same proposal, use tempID and reference them via areaTempID/projectTempID/parentTaskTempID.
- Omit null fields when not needed.

Incoming request and Timeline snapshot:
<<<TIMELINE_REQUEST
{prompt_json}
TIMELINE_REQUEST"""


def extract_json_object(text: str) -> dict[str, Any]:
    stripped = text.strip()
    if stripped.startswith("```"):
        stripped = re.sub(r"^```(?:json)?\s*", "", stripped)
        stripped = re.sub(r"\s*```$", "", stripped)
    try:
        value = json.loads(stripped)
        if isinstance(value, dict):
            return value
    except json.JSONDecodeError:
        pass

    start = stripped.find("{")
    end = stripped.rfind("}")
    if start >= 0 and end > start:
        value = json.loads(stripped[start : end + 1])
        if isinstance(value, dict):
            return value
    raise ValueError("Codex did not return a JSON object.")


def normalize_response(value: dict[str, Any]) -> dict[str, Any]:
    message = value.get("message")
    if isinstance(message, str):
        message = {"text": message}
    if not isinstance(message, dict):
        message = {}
    if not is_valid_uuid(message.get("id")):
        message["id"] = str(uuid.uuid4())
    message["role"] = "assistant"
    message["text"] = str(message.get("text") or "").strip()
    message["createdAt"] = normalize_date(message.get("createdAt") or utc_now())
    if not message["text"]:
        message["text"] = "I reviewed the current timeline but could not produce an answer. Try refining your request."

    warnings = value.get("warnings") if isinstance(value.get("warnings"), list) else []
    normalized_warnings = [str(item) for item in warnings if str(item).strip()]

    proposals = value.get("proposals") if isinstance(value.get("proposals"), list) else []
    normalized_proposals: list[dict[str, Any]] = []
    for proposal in proposals:
        if not isinstance(proposal, dict):
            continue
        proposal.setdefault("id", str(uuid.uuid4()))
        proposal["title"] = str(proposal.get("title") or "Suggested Timeline changes").strip()
        proposal["summary"] = str(proposal.get("summary") or "").strip()
        operations = proposal.get("operations") if isinstance(proposal.get("operations"), list) else []
        normalized_operations: list[dict[str, Any]] = []
        for operation in operations:
            if not isinstance(operation, dict):
                continue
            kind = operation.get("kind")
            if kind not in VALID_OPERATION_KINDS:
                normalized_warnings.append(f"Skipped unsupported operation kind: {kind}")
                continue
            operation = dict(operation)
            operation["id"] = str(operation.get("id") or uuid.uuid4())
            invalid_uuid = False
            for key in UUID_FIELDS:
                raw_id = operation.get(key)
                if raw_id in (None, ""):
                    operation.pop(key, None)
                elif not is_valid_uuid(raw_id):
                    invalid_uuid = True
                    break
            if invalid_uuid:
                normalized_warnings.append(
                    f"Skipped operation with invalid UUID reference: {operation.get('title') or operation.get('name') or kind}"
                )
                continue
            for key in ("startDate", "dueDate"):
                if key in operation:
                    if operation[key] in (None, ""):
                        operation.pop(key, None)
                    else:
                        operation[key] = normalize_date(operation[key])
            normalized_operations.append(operation)
        if normalized_operations:
            proposal["operations"] = normalized_operations
            normalized_proposals.append(proposal)

    return {
        "message": message,
        "proposals": normalized_proposals,
        "warnings": normalized_warnings,
    }


def run_codex(prompt: str) -> str:
    codex_bin = os.environ.get("CODEX_BRIDGE_BIN", "/usr/bin/codex")
    workdir = os.environ.get("CODEX_BRIDGE_WORKDIR", "/opt/timeline-assistant")
    model = os.environ.get("CODEX_BRIDGE_MODEL", "gpt-5.4")
    reasoning_effort = os.environ.get("CODEX_BRIDGE_REASONING_EFFORT", "xhigh").strip()
    timeout = int(os.environ.get("CODEX_EXEC_TIMEOUT_SECONDS", "600"))

    with tempfile.TemporaryDirectory(prefix="timeline-codex-bridge-") as tmpdir:
        output_path = Path(tmpdir) / "last_message.txt"
        command = [
            codex_bin,
            "exec",
            "--ephemeral",
            "--skip-git-repo-check",
            "--sandbox",
            "read-only",
            "--cd",
            workdir,
            "--output-last-message",
            str(output_path),
        ]
        if reasoning_effort:
            command.extend(["-c", f'model_reasoning_effort="{reasoning_effort}"'])
        if model:
            command.extend(["--model", model])
        command.append("-")

        env = os.environ.copy()
        env.setdefault("HOME", str(Path.home()))

        process = subprocess.run(
            command,
            input=prompt,
            text=True,
            capture_output=True,
            check=False,
            timeout=timeout,
            env=env,
        )
        if process.returncode != 0:
            stderr = process.stderr.strip() or process.stdout.strip()
            raise RuntimeError(stderr or f"codex exited with {process.returncode}")
        if output_path.exists():
            result = output_path.read_text(encoding="utf-8").strip()
            if result:
                return result
        return process.stdout.strip()


class TimelineAssistantHandler(BaseHTTPRequestHandler):
    server_version = "TimelineAssistantBridge/0.2"

    def log_message(self, fmt: str, *args: Any) -> None:
        print(f"[timeline-assistant] {self.address_string()} {fmt % args}", flush=True)

    def send_json(self, status: int, payload: dict[str, Any]) -> None:
        body = json.dumps(payload, ensure_ascii=False).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self) -> None:  # noqa: N802
        if self.path == "/health":
            self.send_json(200, {"ok": True, "service": "timeline-assistant", "time": utc_now()})
            return
        self.send_json(404, {"ok": False, "error": "not found"})

    def do_POST(self) -> None:  # noqa: N802
        if self.path != "/v1/chat":
            self.send_json(404, {"ok": False, "error": "not found"})
            return

        expected_token = os.environ.get("TIMELINE_ASSISTANT_TOKEN", "").strip()
        allow_unauthenticated = os.environ.get("TIMELINE_ASSISTANT_ALLOW_UNAUTHENTICATED", "").strip() == "1"
        if not expected_token and not allow_unauthenticated:
            self.send_json(503, {"ok": False, "error": "bridge token is not configured"})
            return
        provided_token = (self.headers.get("X-Timeline-Assistant-Token") or "").strip()
        if expected_token and not hmac.compare_digest(provided_token, expected_token):
            self.send_json(403, {"ok": False, "error": "forbidden"})
            return

        try:
            content_length = int(self.headers.get("Content-Length", "0"))
        except ValueError:
            self.send_json(400, {"ok": False, "error": "invalid content length"})
            return
        if content_length <= 0 or content_length > MAX_BODY_BYTES:
            self.send_json(413, {"ok": False, "error": "request body size is not allowed"})
            return

        try:
            request = json.loads(self.rfile.read(content_length).decode("utf-8"))
        except (UnicodeDecodeError, json.JSONDecodeError) as error:
            self.send_json(400, {"ok": False, "error": f"invalid json: {error}"})
            return
        if not isinstance(request, dict):
            self.send_json(400, {"ok": False, "error": "json body must be an object"})
            return
        if not str(request.get("message") or "").strip():
            self.send_json(400, {"ok": False, "error": "message is required"})
            return

        try:
            raw = run_codex(build_prompt(request))
            response = normalize_response(extract_json_object(raw))
        except Exception as error:  # noqa: BLE001
            self.send_json(500, {"ok": False, "error": str(error)})
            return

        self.send_json(200, {"ok": True, "response": response})


def main() -> None:
    host = os.environ.get("TIMELINE_ASSISTANT_HOST", "127.0.0.1")
    port = int(os.environ.get("TIMELINE_ASSISTANT_PORT", "8789"))
    server = ThreadingHTTPServer((host, port), TimelineAssistantHandler)
    print(f"[timeline-assistant] listening on {host}:{port}", flush=True)
    server.serve_forever()


if __name__ == "__main__":
    main()
