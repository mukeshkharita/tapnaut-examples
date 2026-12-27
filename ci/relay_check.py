"""Checks `tapnaut relay` with an independent TURN client (aioice): two clients allocate on the
relay and exchange data through it, as two emulators' WebRTC would."""

import asyncio
import json
import os
import subprocess
import sys
from pathlib import Path

from aioice import turn

PORT = 3479


async def main() -> int:
    subprocess.run(["tapnaut", "relay", "start", "--port", str(PORT)], check=True)
    info = json.loads((Path(os.environ.get("TAPNAUT_HOME", Path.home() / ".tapnaut")) / "relay.json").read_text())
    got: asyncio.Queue = asyncio.Queue()

    class Proto(asyncio.DatagramProtocol):
        def __init__(self, name):
            self.name = name

        def datagram_received(self, data, addr):
            got.put_nowait((self.name, data))

    try:
        ends = []
        for name in ("alice", "bob"):
            ends.append(await turn.create_turn_endpoint(
                lambda n=name: Proto(n), server_addr=("127.0.0.1", PORT), username=info["username"],
                password=info["password"], lifetime=600, channel_refresh_time=60))
        (ta, _), (tb, _) = ends
        ta.sendto(b"hello bob", tb.get_extra_info("sockname"))
        tb.sendto(b"hello alice", ta.get_extra_info("sockname"))
        received = sorted([(await asyncio.wait_for(got.get(), 10)) for _ in range(2)])
        print("relayed:", received)
        ok = received == [("alice", b"hello alice"), ("bob", b"hello bob")]
        ta.close()
        tb.close()
    finally:
        subprocess.run(["tapnaut", "relay", "stop"], check=False)
    print("TURN relay check:", "passed" if ok else "FAILED")
    return 0 if ok else 1


sys.exit(asyncio.run(main()))
