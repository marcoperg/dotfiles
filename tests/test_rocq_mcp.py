"""Opt-in integration test against a prepared UniMath source checkout."""
import json
import os
from pathlib import Path
import subprocess
import unittest


WORKSPACE = os.environ.get("ROCQ_TEST_WORKSPACE")
SERVER = Path(__file__).resolve().parents[1] / "dotfiles/opencode-v2/rocq/rocq-mcp"


@unittest.skipUnless(WORKSPACE, "set ROCQ_TEST_WORKSPACE to a prepared Dune root")
class RocqMcpTests(unittest.TestCase):
    def test_transparent_unimath_proof(self):
        root = Path(WORKSPACE).expanduser().resolve()
        library = root if (root / "coq-unimath.opam").is_file() else root / "UniMath"
        file = str(library / "UniMath/Foundations/PartB.v")
        requests = [
            {"id": 0, "method": "initialize", "params": {
                "protocolVersion": "2025-11-25", "capabilities": {},
                "clientInfo": {"name": "unimath-smoke", "version": "1"}}},
            {"method": "notifications/initialized"},
        ]

        def call(name, **args):
            requests.append({"id": len(requests), "method": "tools/call",
                             "params": {"name": name, "arguments": args}})

        call("open", file=file, theorem="isofhlevelsn")
        call("step", text="Proof. simpl.")
        call("rollback", count=1)
        call("step", text="intros x y. exact (f x x y).")
        call("state")
        call("step", text="Defined.")
        call("dune_build", file=file)

        data = "".join(json.dumps({"jsonrpc": "2.0", **r}) + "\n" for r in requests)
        result = subprocess.run([SERVER], input=data, text=True, stdout=subprocess.PIPE,
                                check=True, timeout=180)
        replies = [json.loads(line)["result"] for line in result.stdout.splitlines()]
        self.assertEqual(len(replies), len(requests) - 1)
        for reply in replies[1:]:
            self.assertFalse(reply["isError"], reply)
        opened, _, undo, solved, state, closed, built = [
            r["content"][0]["text"] for r in replies[1:]]
        self.assertIn("isofhlevel (S n) X", opened)
        self.assertIn("rolled back 1", undo)
        self.assertIn("goals: 0", solved)
        self.assertNotIn("Qed.", state)
        self.assertIn("PROOF COMPLETE", closed)
        self.assertIn("Defined.", closed)
        self.assertIn("PartB.vo", built)


if __name__ == "__main__":
    unittest.main()
