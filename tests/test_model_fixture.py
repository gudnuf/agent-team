"""Regression tests for deterministic model-fixture tool sequencing."""

import json
import unittest

import model_fixture


CHANNEL = "01234567-89ab-cdef-0123-456789abcdef"
EVENT = "a" * 64
STANDING_PROMPT = """Send multiline content through stdin with real newlines:
`printf 'a\\n\\nb\\n' | buzz messages send ... --content -`.
Never put a visible \\n in a message.
For ordinary replies, use --reply-to on `buzz messages send`.
"""


def harness_messages():
    return [
        {"role": "system", "content": STANDING_PROMPT},
        {
            "role": "user",
            "content": (
                f"Event ID: {EVENT}\nChannel: demo (#{CHANNEL})\n"
                "@Assistant use your shell tool to write demo-output.txt "
                "in your work directory; then reply with HARNESS_OK."
            ),
        },
    ]


def only_tool_call(response):
    message = response["choices"][0]["message"]
    assert message["content"] is None
    assert len(message["tool_calls"]) == 1
    return message


def append_exchange(messages, response, tool_call_id, result):
    messages.append(response["choices"][0]["message"])
    messages.append(
        {"role": "tool", "tool_call_id": tool_call_id, "content": result}
    )


class ModelFixtureTest(unittest.TestCase):
    def test_write_then_real_send_despite_standing_prompt(self):
        messages = harness_messages()
        first = model_fixture.completion({"messages": messages})
        write = only_tool_call(first)
        self.assertEqual(write["tool_calls"][0]["id"], "call_synthetic_write")
        self.assertEqual(
            write["tool_calls"][0]["function"]["name"],
            "buzz-dev-mcp__shell",
        )

        append_exchange(
            messages, first, "call_synthetic_write", '{"exit_code":0}'
        )
        second = model_fixture.completion({"messages": messages})
        send = only_tool_call(second)
        self.assertEqual(send["tool_calls"][0]["id"], "call_synthetic_reply")
        command = json.loads(
            send["tool_calls"][0]["function"]["arguments"]
        )["command"]
        self.assertIn("buzz messages send", command)
        self.assertIn(f"--channel {CHANNEL}", command)
        self.assertIn(f"--reply-to {EVENT}", command)

        append_exchange(
            messages, second, "call_synthetic_reply", '{"exit_code":0}'
        )
        final = model_fixture.completion({"messages": messages})
        self.assertEqual(final["choices"][0]["message"], {
            "role": "assistant",
            "content": "",
        })
        self.assertEqual(final["choices"][0]["finish_reason"], "stop")

    def test_unrelated_result_does_not_impersonate_the_write(self):
        messages = harness_messages()
        messages.append({
            "role": "tool",
            "tool_call_id": "call_unrelated",
            "content": "call_synthetic_write appeared in this text only",
        })
        response = model_fixture.completion({"messages": messages})
        self.assertEqual(
            only_tool_call(response)["tool_calls"][0]["id"],
            "call_synthetic_write",
        )

    def test_failed_send_result_does_not_end_the_turn(self):
        messages = harness_messages()
        first = model_fixture.completion({"messages": messages})
        append_exchange(messages, first, "call_synthetic_write", '{"exit_code":0}')
        second = model_fixture.completion({"messages": messages})
        append_exchange(messages, second, "call_synthetic_reply", '{"exit_code":127}')
        response = model_fixture.completion({"messages": messages})
        self.assertEqual(
            only_tool_call(response)["tool_calls"][0]["id"],
            "call_synthetic_reply",
        )

    def test_hermes_still_returns_its_plain_text_probe(self):
        response = model_fixture.completion({
            "messages": [{"role": "user", "content": "reply with HERMES_OK"}]
        })
        self.assertEqual(
            response["choices"][0]["message"]["content"], "HERMES_OK"
        )
        self.assertNotIn("tool_calls", response["choices"][0]["message"])

    def test_hermes_stream_preserves_text_and_terminal_usage(self):
        # Hermes uses chat-completions streaming through LiteLLM. A JSON
        # chat.completion in reply to stream=true is reduced to an empty chunk.
        response = model_fixture.completion({
            "messages": [{"role": "user", "content": "reply with HERMES_OK"}],
            "stream": True,
            "stream_options": {"include_usage": True},
        })
        chunks = list(model_fixture.stream_chunks(response, include_usage=True))
        self.assertEqual(chunks[0]["object"], "chat.completion.chunk")
        self.assertEqual(chunks[0]["choices"][0]["delta"], {
            "role": "assistant",
            "content": "HERMES_OK",
        })
        self.assertEqual(chunks[1]["choices"][0]["finish_reason"], "stop")
        self.assertEqual(chunks[2]["choices"], [])
        self.assertEqual(chunks[2]["usage"], response["usage"])
        self.assertNotIn("usage", chunks[0])

    def test_stream_tool_calls_are_indexed_and_textless(self):
        response = model_fixture.completion({"messages": harness_messages()})
        chunks = list(model_fixture.stream_chunks(response))
        call = chunks[0]["choices"][0]["delta"]["tool_calls"][0]
        self.assertEqual(call["index"], 0)
        self.assertEqual(call["id"], "call_synthetic_write")
        self.assertIsNone(chunks[0]["choices"][0]["delta"]["content"])
        self.assertEqual(chunks[1]["choices"][0]["finish_reason"], "tool_calls")
        self.assertEqual(len(chunks), 2)

    def test_protocol_diagnostic_is_metadata_only(self):
        metadata = model_fixture.request_metadata({
            "stream": True,
            "messages": [
                {"role": "system", "content": "private prompt text"},
                {"role": "user", "content": [{"type": "text", "text": "..."}]},
                {"role": "assistant", "content": None},
            ],
            "api_key": "must-not-be-logged",
        })
        self.assertEqual(metadata, {
            "stream": True,
            "roles": ["system", "user", "assistant"],
            "content_shapes": ["str", "list", "none"],
        })
        serialized = json.dumps(metadata)
        self.assertNotIn("private prompt text", serialized)
        self.assertNotIn("must-not-be-logged", serialized)


if __name__ == "__main__":
    unittest.main()
