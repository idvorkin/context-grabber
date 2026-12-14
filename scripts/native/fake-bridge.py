#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.11"
# dependencies = ["websockets>=13"]
# ///
"""A fake voice bridge for the native app's simulator smoke run (docs/TESTING.md).

It speaks just enough of the real bridge's wire format (`handle_browser` in the Cockpit repo's voice_bridge.py)
to walk a call through every boundary: it answers `start` with `ready` at 16 kHz, acknowledges each `mic_probe`,
and once a few mic frames have arrived it plays the recognizer and Tony — a partial, a final, Tony's sentence
and one second of PCM down — then a turn end. `stop` is answered with `closed`. Every connection's summary is
appended as one JSON line to the report file, which the smoke script reads beside the app's session log.

With `drop`, every connection is cut once ten mic frames have arrived, with no `closed`: a call that goes wrong,
for the automatic report (story 248).

With `resume` or `refuse` (bead context-grabber-udt4, stories 1810, 1811, Larry's frames of 2026-12-04): `ready` carries
a `resume_token`, and the first call's connection is cut once, after Tony's sentence. `resume` answers the phone's
`resume` with `ready` and `resumed: true`, then a new held row; `refuse` answers
`error` with code `resume_failed` and closes, and the phone's fresh call then runs as usual.

A connection to the path `/unheard` (story 1837, bead context-grabber-dev), whatever the mode, plays a slow agent
instead: once UNHEARD_FRAME mic frames have arrived (5 s of the synthetic mic, so the UI test is looking by then) Igor's
sentence is finished (`speech_final`, so the phone shows *sent*), and the agent's account of it, Larry's answer and the
turn end come only UNHEARD_SECONDS (18 s) later, 10 s past the phone's 8 s *not heard yet*.

Usage: scripts/native/fake-bridge.py <port> <report.jsonl> [drop|resume|refuse]
"""

import asyncio
import json
import math
import struct
import sys
import uuid

import websockets
from websockets.asyncio.server import serve

OUT_RATE = 16000


def tone(seconds: float, hz: float = 330) -> bytes:
    n = int(OUT_RATE * seconds)
    return b"".join(struct.pack("<h", int(8000 * math.sin(2 * math.pi * hz * i / OUT_RATE))) for i in range(n))


cut_ready = None
UNHEARD_FRAME = 50
UNHEARD_SECONDS = 18.0


async def slow_agent(ws) -> None:
    """Story 1837: the sentence is sent, and the agent has it only after UNHEARD_SECONDS."""
    await ws.send(json.dumps({"type": "stt_partial", "text": "are you"}))
    await ws.send(json.dumps({"type": "stt_final", "text": "are you there", "speech_final": True}))
    await asyncio.sleep(UNHEARD_SECONDS)
    await ws.send(json.dumps({"type": "transcript", "who": "igor", "text": "are you there"}))
    await ws.send(json.dumps({"type": "transcript", "who": "larry", "text": "Sorry, I'm here now."}))
    await ws.send(json.dumps({"type": "turn_end"}))


async def handle(ws, report_path: str, mode: str) -> None:
    global cut_ready
    # Story 1837: the path picks a slow agent for this connection alone, so one bridge serves every UI test.
    unheard = (getattr(getattr(ws, "request", None), "path", "") or "").split("?")[0] == "/unheard"
    if unheard:
        mode = ""
    drop = mode == "drop"
    slow = None
    summary = {"start": None, "texts": [], "binary_frames": 0, "binary_bytes": 0, "stopped": False, "diagnostics_bytes": 0}
    ready = None
    spoke = False
    try:
        async for message in ws:
            if isinstance(message, bytes):
                summary.setdefault("first", "binary")
                summary["binary_frames"] += 1
                summary["binary_bytes"] += len(message)
                if drop and summary["binary_frames"] == 10:
                    summary["dropped"] = True
                    await ws.close(code=1011, reason="fake bridge drop")
                    break
                if summary["binary_frames"] == UNHEARD_FRAME and not spoke and unheard:
                    spoke = True
                    summary["unheard"] = True
                    slow = asyncio.create_task(slow_agent(ws))
                if summary["binary_frames"] == 5 and not spoke and not unheard:
                    spoke = True
                    await ws.send(json.dumps({"type": "stt_partial", "text": "hello"}))
                    await ws.send(json.dumps({"type": "stt_final", "text": "hello Larry"}))
                    # #467, #897, story 216: each sentence is heard before Larry answers; the late final restates the
                    # first, and the second is finished (speech_final) first, so it is sent in the live line.
                    await ws.send(json.dumps({"type": "transcript", "who": "igor", "text": "hello Larry"}))
                    await ws.send(json.dumps({"type": "stt_final", "text": "hello Larry"}))
                    await ws.send(json.dumps({"type": "stt_partial", "text": "are you"}))
                    await ws.send(json.dumps({"type": "stt_final", "text": "are you there", "speech_final": True}))
                    await ws.send(json.dumps({"type": "transcript", "who": "igor", "text": "are you there"}))
                    await ws.send(json.dumps({"type": "transcript", "who": "larry", "text": "Hi Igor, this is the fake bridge."}))
                    pcm = tone(1.0)
                    frame = OUT_RATE // 20 * 2  # 50 ms
                    for i in range(0, len(pcm), frame):
                        await ws.send(pcm[i : i + frame])
                    await ws.send(json.dumps({"type": "turn_end"}))
                if ready and "resume_token" in ready and summary["binary_frames"] == 20 and cut_ready is None:
                    cut_ready = ready
                    summary["cut"] = True
                    ws.transport.abort()
                    break
                continue
            m = json.loads(message)
            kind = m.get("type")
            summary.setdefault("first", kind)
            summary["texts"].append(kind)
            if kind == "start":
                summary["start"] = m
                session = uuid.uuid4().hex
                summary["session"] = session
                ready = {"type": "ready", "out_rate": OUT_RATE, "backend": m.get("backend"), "session": session}
                if mode in ("resume", "refuse"):
                    ready["resume_token"] = uuid.uuid4().hex
                await ws.send(json.dumps(ready))
                # Story 1078: the Cockpit names the call's own chat thread (Cockpit story 321's `call_thread` row).
                await ws.send(json.dumps({"seq": 1, "type": "call_thread", "session": session, "thread": "fake-call-thread"}))
            elif kind == "resume":
                session = m.get("session")
                token_ok = cut_ready is not None and m.get("token") == cut_ready["resume_token"]
                summary["resume"] = {"session": session, "token_ok": token_ok}
                if (mode != "resume" or not token_ok or session != cut_ready["session"]
                        or summary["first"] != "resume" or summary["texts"] != ["resume"]):
                    summary["refused"] = True
                    await ws.send(json.dumps({"type": "error", "code": "resume_failed", "message": "no such session"}))
                    await ws.close()
                    break
                summary["resumed"] = True
                summary["session"] = session
                await ws.send(json.dumps({
                    **cut_ready, "resumed": True, "last_reply_complete": True, "transport": "websocket",
                }))
                await ws.send(json.dumps({"type": "transcript", "who": "larry", "text": "Still here after the drop."}))
                spoke = True  # the resumed connection doesn't play the opening again
            elif kind == "devices":
                # #1699, story 1808: the phone's microphones and outputs; the first one is kept for the smoke.
                summary.setdefault("devices", m)
                if m.get("reason") == "start" and not drop and mode not in ("resume", "refuse"):
                    # Story 1822: ask for a microphone that isn't there (refused), then the first listed one.
                    first = (m.get("inputs") or [{}])[0].get("id")
                    await ws.send(json.dumps({"type": "set_input", "id": "no-such-mic", "request_id": "smoke-0"}))
                    await ws.send(json.dumps({"type": "set_input", "id": first, "request_id": "smoke-1"}))
                elif m.get("reason") == "set_input":
                    summary.setdefault("set_input", []).append(
                        {"request_id": m.get("request_id"), "ok": m.get("ok"), "error": m.get("error")})
            elif kind == "mic_probe":
                await ws.send(json.dumps({"type": "mic_ack", "token": m.get("token")}))
            elif kind == "diagnostics":
                summary["diagnostics_bytes"] = len(m.get("text", ""))
            elif kind == "stop":
                summary["stopped"] = True
                await ws.send(json.dumps({"type": "closed", "reason": "stopped"}))
                await ws.close()
    except websockets.ConnectionClosed:
        pass
    finally:
        if slow is not None:
            slow.cancel()
        with open(report_path, "a") as f:
            f.write(json.dumps(summary) + "\n")


async def main() -> None:
    port, report_path = int(sys.argv[1]), sys.argv[2]
    mode = sys.argv[3] if len(sys.argv) > 3 else ""
    async with serve(lambda ws: handle(ws, report_path, mode), "localhost", port, max_size=None):
        print(f"fake bridge on ws://localhost:{port}", flush=True)
        await asyncio.Future()


if __name__ == "__main__":
    asyncio.run(main())
