"""Small deterministic OpenAI-compatible fixture for the disposable demo.

It returns tool calls to the native harness and plain text to Hermes. It never
loads a model or makes a network request. This is a test fixture, not a useful AI.
"""

import json
import re
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer


def reply(content=None, tool_calls=None, identifier="chatcmpl-synthetic"):
    message = {"role": "assistant", "content": content}
    if tool_calls:
        message["tool_calls"] = tool_calls
    return {
        "id": identifier,
        "object": "chat.completion",
        "created": 1,
        "model": "synthetic-small",
        "choices": [
            {
                "index": 0,
                "message": message,
                "finish_reason": "tool_calls" if tool_calls else "stop",
            }
        ],
        "usage": {
            "prompt_tokens": 1,
            "completion_tokens": 1,
            "total_tokens": 2,
        },
    }


def successful_tool_results(messages):
    """Return tool calls paired with a preceding call and successful result."""
    calls = set()
    results = set()
    for message in messages:
        if message.get("role") == "assistant":
            calls.update(
                call["id"]
                for call in message.get("tool_calls", [])
                if call.get("type") == "function" and "id" in call
            )
        elif message.get("role") == "tool":
            identifier = message.get("tool_call_id")
            if identifier not in calls:
                continue
            try:
                outcome = json.loads(message.get("content") or "")
            except (TypeError, ValueError):
                outcome = {}
            if isinstance(outcome, dict) and outcome.get("exit_code") == 0:
                results.add(identifier)
            else:
                # Results are from disposable synthetic shell calls. Keep the
                # error diagnosis while never logging environment or prompts.
                print(
                    f"synthetic-model tool_not_successful id={identifier} "
                    f"result={str(message.get('content'))[:1600]}",
                    flush=True,
                )
    return results


def completion(request):
    messages = request.get("messages", [])
    text = json.dumps(messages)
    # The harness model supplies fully qualified MCP names, not model-specific
    # shorthand. This is a deterministic transport test, not model behavior.
    harness_prompt = "write demo-output.txt" in text and "shell" in text
    # Only successful structured results advance the conversation. Standing
    # instructions mention `buzz messages send`, and the reply guard can mention
    # either call id; neither is evidence that its tool ran or published an event.
    results = successful_tool_results(messages)
    write_done = "call_synthetic_write" in results
    reply_done = "call_synthetic_reply" in results
    if harness_prompt and not write_done:
        return reply(
            tool_calls=[
                {
                    "id": "call_synthetic_write",
                    "type": "function",
                    "function": {
                        "name": "buzz-dev-mcp__shell",
                        "arguments": json.dumps(
                            {
                                "command": "printf 'synthetic harness write\\n' > demo-output.txt && test -s demo-output.txt"
                            }
                        ),
                    },
                }
            ]
        )
    if harness_prompt and write_done and not reply_done:
        # The source ACP renders channel and event id as prompt text, not as
        # provider-level message fields. Read only these public routing ids.
        routing = "\n".join(
            str(message.get("content") or "")
            for message in request.get("messages", [])
            if message.get("role") == "user"
        )
        channel = re.search(
            r"(?:^|[#(\s])([0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12})(?:$|[)\s])",
            routing,
            re.MULTILINE,
        )
        event = re.search(r"(?:Event ID: |--reply-to )([0-9a-f]{64})", routing)
        assert channel is not None and event is not None, (
            "synthetic turn must include public Buzz routing"
        )
        return reply(
            tool_calls=[
                {
                    "id": "call_synthetic_reply",
                    "type": "function",
                    "function": {
                        "name": "buzz-dev-mcp__shell",
                        "arguments": json.dumps(
                            {
                                "command": "printf 'HARNESS_OK\\n' | buzz messages send "
                                f"--channel {channel.group(1)} --reply-to {event.group(1)} --content -"
                            }
                        ),
                    },
                }
            ]
        )
    # The final fixture response is internal only. Acceptance reads the
    # channel event published by call_synthetic_reply, not this model text.
    if harness_prompt and write_done and reply_done:
        return reply("")
    if "HERMES_OK" in text:
        return reply("HERMES_OK")
    return reply(
        "Synthetic local model: ask the synthetic agents for their demo response."
    )


def request_metadata(request):
    """Return sanitized request shape for protocol diagnostics, never prompt text."""
    return {
        "stream": request.get("stream") is True,
        "roles": [message.get("role") for message in request.get("messages", [])],
        "content_shapes": [
            "none"
            if message.get("content") is None
            else type(message.get("content")).__name__
            for message in request.get("messages", [])
        ],
    }


def stream_chunks(response, include_usage=False):
    """Translate one completion into ordinary OpenAI-compatible SSE chunks.

    A non-streamed JSON response to ``stream=true`` is not a valid substitute:
    LiteLLM converts its missing streaming deltas to one empty chunk.
    """
    choice = response["choices"][0]
    message = choice["message"]
    delta = {"role": "assistant", "content": message.get("content")}
    if message.get("tool_calls"):
        delta["tool_calls"] = [
            {"index": index, **call}
            for index, call in enumerate(message["tool_calls"])
        ]

    def chunk(choices, usage=None):
        value = {
            key: response[key]
            for key in ("id", "created", "model")
        }
        value.update({"object": "chat.completion.chunk", "choices": choices})
        if usage is not None:
            value["usage"] = usage
        return value

    yield chunk([{
        "index": choice["index"],
        "delta": delta,
        "finish_reason": None,
    }])
    yield chunk([{
        "index": choice["index"],
        "delta": {},
        "finish_reason": choice["finish_reason"],
    }])
    if include_usage:
        yield chunk([], usage=response["usage"])


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, fmt, *args):
        print("synthetic-model " + fmt % args, flush=True)

    def log_request_metadata(self, request):
        print(
            "synthetic-model request_metadata "
            + json.dumps(request_metadata(request), separators=(",", ":")),
            flush=True,
        )

    def send_json(self, value, status=200):
        payload = json.dumps(value).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(payload)))
        self.end_headers()
        self.wfile.write(payload)

    def send_stream(self, response, request):
        self.send_response(200)
        self.send_header("Content-Type", "text/event-stream")
        self.send_header("Cache-Control", "no-cache")
        self.send_header("Transfer-Encoding", "chunked")
        self.end_headers()
        options = request.get("stream_options") or {}
        chunks = stream_chunks(response, options.get("include_usage") is True)

        def send_data(value):
            payload = f"data: {value}\n\n".encode()
            self.wfile.write(f"{len(payload):X}\r\n".encode() + payload + b"\r\n")

        for chunk in chunks:
            send_data(json.dumps(chunk, separators=(",", ":")))
        send_data("[DONE]")
        self.wfile.write(b"0\r\n\r\n")
        print(
            f"synthetic-model response_metadata mode=sse "
            f"content_length={len(response['choices'][0]['message'].get('content') or '')} "
            f"tool_calls={len(response['choices'][0]['message'].get('tool_calls') or [])}",
            flush=True,
        )

    def do_GET(self):
        if self.path in ("/health", "/v1/models"):
            self.send_json(
                {
                    "object": "list",
                    "data": [{"id": "synthetic-small", "object": "model"}],
                }
            )
        else:
            self.send_json({"error": {"message": "not found"}}, 404)

    def do_POST(self):
        if not self.path.startswith("/v1/"):
            self.send_json({"error": {"message": "not found"}}, 404)
            return
        try:
            length = int(self.headers.get("Content-Length", "0"))
            request = json.loads(self.rfile.read(length))
            self.log_request_metadata(request)
            if self.path.endswith("/chat/completions"):
                response = completion(request)
                if request.get("stream") is True:
                    self.send_stream(response, request)
                else:
                    self.send_json(response)
            elif self.path.endswith("/models"):
                self.send_json(
                    {
                        "object": "list",
                        "data": [{"id": "synthetic-small", "object": "model"}],
                    }
                )
            else:
                self.send_json(
                    {
                        "error": {
                            "message": "fixture supports chat completions only"
                        }
                    },
                    400,
                )
        except Exception as error:
            self.send_json({"error": {"message": type(error).__name__}}, 400)


if __name__ == "__main__":
    ThreadingHTTPServer(("127.0.0.1", 4401), Handler).serve_forever()
