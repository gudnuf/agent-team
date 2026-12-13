"""Small deterministic OpenAI-compatible fixture for the disposable demo.

It returns tool calls to the native harness and plain text to Hermes. It never
loads a model or makes a network request. This is a test fixture, not a useful AI.
"""
import json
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
        "choices": [{"index": 0, "message": message, "finish_reason": "tool_calls" if tool_calls else "stop"}],
        "usage": {"prompt_tokens": 1, "completion_tokens": 1, "total_tokens": 2},
    }


def completion(request):
    text = json.dumps(request.get("messages", []))
    # Hermes can ask for workspace/bootstrap operations before its final reply.
    harness_prompt = "write demo-output.txt" in text and "shell" in text
    if harness_prompt and '"role": "tool"' not in text and '"role":"tool"' not in text:
        return reply(tool_calls=[{
            "id": "call_synthetic_write",
            "type": "function",
            "function": {"name": "shell", "arguments": json.dumps({
                "command": "printf 'synthetic harness write\\n' > demo-output.txt && test -s demo-output.txt"
            })},
        }])
    if harness_prompt and ('"role": "tool"' in text or '"role":"tool"' in text):
        return reply("HARNESS_OK")
    if "HERMES_OK" in text:
        return reply("HERMES_OK")
    return reply("Synthetic local model: ask the synthetic agents for their demo response.")


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, fmt, *args):
        print("synthetic-model " + fmt % args, flush=True)

    def send_json(self, value, status=200):
        payload = json.dumps(value).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(payload)))
        self.end_headers()
        self.wfile.write(payload)

    def do_GET(self):
        if self.path in ("/health", "/v1/models"):
            self.send_json({"object": "list", "data": [{"id": "synthetic-small", "object": "model"}]})
        else:
            self.send_json({"error": {"message": "not found"}}, 404)

    def do_POST(self):
        if not self.path.startswith("/v1/"):
            self.send_json({"error": {"message": "not found"}}, 404)
            return
        try:
            length = int(self.headers.get("Content-Length", "0"))
            request = json.loads(self.rfile.read(length))
            if self.path.endswith("/chat/completions"):
                self.send_json(completion(request))
            elif self.path.endswith("/models"):
                self.send_json({"object": "list", "data": [{"id": "synthetic-small", "object": "model"}]})
            else:
                self.send_json({"error": {"message": "fixture supports chat completions only"}}, 400)
        except Exception as error:
            self.send_json({"error": {"message": type(error).__name__}}, 400)


ThreadingHTTPServer(("127.0.0.1", 4401), Handler).serve_forever()
