"""Behaviour tests for session-digest. Run: python3 -m unittest discover skills/retro/scripts"""

import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).with_name("session-digest")


def entry(id_, parent, role=None, **fields):
    record = {"type": "message" if role else fields.pop("type"), "id": id_}
    record["parentId"] = parent
    if role:
        record["message"] = {"role": role, **fields}
    else:
        record.update(fields)
    return record


def tool_call(id_, parent, call_id, name, arguments, output_tokens=0):
    content = [
        {"type": "toolCall", "id": call_id, "name": name, "arguments": arguments}
    ]
    usage = {"output": output_tokens, "input": 0, "cacheRead": 0, "cacheWrite": 0}
    return entry(id_, parent, "assistant", content=content, usage=usage)


def tool_result(id_, parent, call_id, text, is_error=False):
    content = [{"type": "text", "text": text}]
    return entry(
        id_, parent, "toolResult", toolCallId=call_id, content=content, isError=is_error
    )


def user(id_, parent, text):
    return entry(id_, parent, "user", content=[{"type": "text", "text": text}])


# A session the user rewound: the first attempt (u1 → a1 → r1) was abandoned,
# and the active branch restarts from the session root with u2, then a second
# prompt u3 opens turn 2.
REWOUND_SESSION = [
    {"type": "session", "id": "01abc", "cwd": "/repo", "timestamp": "t0"},
    user("u1", None, "first attempt"),
    tool_call("a1", "u1", "c1", "write", {"path": "/repo/src/abandoned.ts"}),
    tool_result("r1", "a1", "c1", "ok"),
    user("u2", None, "second attempt"),
    tool_call(
        "a2", "u2", "c2", "edit", {"path": "/repo/src/__tests__/cart.test.ts"}, 700
    ),
    tool_result("r2", "a2", "c2", "boom", is_error=True),
    tool_call("a3", "r2", "c3", "edit", {"path": "/repo/src/cart.ts"}, 600),
    tool_result("r3", "a3", "c3", "x" * 2500),
    user("u3", "r3", "now tidy up"),
    tool_call("a4", "u3", "c4", "bash", {"command": "git status"}),
    tool_result("r4", "a4", "c4", "clean"),
]


def run(*args, session=REWOUND_SESSION):
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / "2026-01-01T00-00-00-000Z_01abc.jsonl"
        _ = path.write_text("\n".join(json.dumps(e) for e in session))
        return subprocess.run(
            [sys.executable, str(SCRIPT), str(path), *args],
            capture_output=True,
            text=True,
            check=False,
        )


def section(out, heading):
    body = out.split(f"## {heading}")[1].split("\n", 1)[1]
    return body.split("\n\n")[0].strip()


class SummaryTest(unittest.TestCase):
    def test_follows_the_active_branch_after_a_rewind(self):
        out = run().stdout
        self.assertIn("1 abandoned branch(es)", out)
        self.assertIn("second attempt", out)
        self.assertNotIn("first attempt", out)
        self.assertNotIn("abandoned.ts", out)

    def test_lists_only_test_files_as_tests(self):
        tests = section(run().stdout, "Test files touched")
        self.assertEqual(tests, "src/__tests__/cart.test.ts  #1")

    def test_overview_has_one_line_per_turn_with_its_own_calls_and_tokens(self):
        turns = section(run().stdout, "Turns").splitlines()
        self.assertEqual(len(turns), 2)
        self.assertRegex(turns[0], r"^T1 +#1-#2 +2 calls +1 err +1\.3k out +U second")
        self.assertRegex(turns[1], r"^T2 +#3-#3 +1 calls +0 err +0 out +U now tidy up")

    def test_keeps_the_summary_short_for_a_heavy_session(self):
        session = [{"type": "session", "id": "01abc", "cwd": "/repo"}]
        parent = None
        for i in range(400):
            session.append(user(f"u{i}", parent, f"prompt {i} " + "word " * 200))
            session.append(
                tool_call(f"a{i}", f"u{i}", f"c{i}", "bash", {"command": "false"})
            )
            session.append(tool_result(f"r{i}", f"a{i}", f"c{i}", "e", is_error=True))
            parent = f"r{i}"
        out = run(session=session).stdout
        self.assertIn("… 375 more", out)
        self.assertLess(len(out), 120_000)


class DrillDownTest(unittest.TestCase):
    def test_turn_shows_only_that_turn(self):
        out = run("--turn", "2").stdout
        self.assertIn("now tidy up", out)
        self.assertIn("#3 bash  git status", out)
        self.assertNotIn("cart.ts", out)

    def test_calls_range_joins_each_call_to_its_result(self):
        out = run("--calls", "1-2").stdout
        self.assertIn("#1 edit  src/__tests__/cart.test.ts  → 4 chars, ERROR", out)
        self.assertIn("#2 edit  src/cart.ts  → 2.5k chars", out)
        self.assertNotIn("git status", out)

    def test_call_shows_the_full_result(self):
        self.assertIn("x" * 2500, run("--call", "2").stdout)

    def test_rejects_a_call_number_out_of_range(self):
        result = run("--call", "4")
        self.assertEqual(result.returncode, 1)
        self.assertIn("tool call #4 does not exist (1-3)", result.stderr)


class ConversationAndSearchTest(unittest.TestCase):
    def test_conversation_shows_full_prompts_and_replies_without_tool_calls(self):
        long_prompt = "please " + "really " * 1000 + "fix it"
        session = [
            {"type": "session", "id": "01abc", "cwd": "/repo"},
            user("u1", None, long_prompt),
            tool_call("a1", "u1", "c1", "bash", {"command": "git status"}),
            tool_result("r1", "a1", "c1", "clean"),
            entry("a2", "r1", "assistant", content=[{"type": "text", "text": "Done."}]),
        ]
        out = run("--conversation", session=session).stdout
        self.assertIn(long_prompt, out)
        self.assertIn("Done.", out)
        self.assertNotIn("git status", out)

    def test_grep_finds_matches_in_arguments_results_and_thinking(self):
        session = [
            {"type": "session", "id": "01abc", "cwd": "/repo"},
            user("u1", None, "go"),
            tool_call("a1", "u1", "c1", "bash", {"command": "cat lefthook.yml"}),
            tool_result("r1", "a1", "c1", "nothing here"),
            tool_call("a2", "r1", "c2", "bash", {"command": "ls"}),
            tool_result("r2", "a2", "c2", "core.hooksPath is unset"),
            entry(
                "a3",
                "r2",
                "assistant",
                content=[
                    {"type": "thinking", "thinking": "No pre-commit hook runs lint."}
                ],
            ),
        ]
        out = run("--grep", "lefthook|hooksPath|pre-commit", session=session).stdout
        self.assertIn("#1 bash", out)
        self.assertIn("#2 bash", out)
        self.assertIn("No pre-commit hook runs lint.", out)
        self.assertNotIn("nothing here", out)

    def test_summary_lists_the_skills_that_were_available(self):
        listing = "<available_skills><skill><name>tdd</name></skill>"
        listing += "<skill><name>testing</name></skill></available_skills>"
        system = entry("s1", None, "system", content="", sections={"skills": listing})
        session = [{"type": "session", "id": "01abc", "cwd": "/repo"}, system]
        self.assertIn("available (2): tdd, testing", run(session=session).stdout)


class TestPathTest(unittest.TestCase):
    def test_recognises_common_test_layouts(self):
        session = [{"type": "session", "id": "01abc"}]
        paths = [
            "pkg/cart_test.go",
            "tests/test_cart.py",
            "lib/cart.spec.ts",
            "src/main.rs",
            "docs/testing.md",
            "docs/specs/remove-tenancy.md",
        ]
        parent = None
        for i, path in enumerate(paths):
            session.append(tool_call(f"a{i}", parent, f"c{i}", "write", {"path": path}))
            parent = f"a{i}"
        tests = section(run(session=session).stdout, "Test files touched")
        self.assertEqual([line.split()[0] for line in tests.splitlines()], paths[:3])

    def test_finds_test_files_written_through_bash_but_not_ones_only_read(self):
        commands = [
            "python3 - <<'EOF'\np='src/access/published.test.ts'\ns=open(p).read()\nopen(p,'w').write(s)\nEOF",
            "sed -i 's/a/b/' /repo/lib/cart.spec.ts",
            "cat src/only-read.test.ts | head",
            "rg -n tenant src/also-read.test.ts",
            "pnpm vitest run src/run-only.test.ts > /tmp/vitest.log 2>&1",
        ]
        session = [{"type": "session", "id": "01abc", "cwd": "/repo"}]
        parent = None
        for i, command in enumerate(commands):
            session.append(
                tool_call(f"a{i}", parent, f"c{i}", "bash", {"command": command})
            )
            parent = f"a{i}"
        tests = section(run(session=session).stdout, "Test files touched")
        self.assertEqual(
            [line.strip() for line in tests.splitlines()],
            [
                "src/access/published.test.ts  #1 (bash)",
                "lib/cart.spec.ts  #2 (bash)",
            ],
        )

    def test_merges_a_relative_bash_path_into_the_full_path(self):
        session = [
            {"type": "session", "id": "01abc", "cwd": "/repo"},
            tool_call("a1", None, "c1", "edit", {"path": "/repo/pkg/tests/a.test.ts"}),
            tool_call(
                "a2",
                "a1",
                "c2",
                "bash",
                {"command": "cd pkg && sed -i s/x/y/ tests/a.test.ts"},
            ),
        ]
        tests = section(run(session=session).stdout, "Test files touched")
        self.assertEqual(tests, "pkg/tests/a.test.ts  #1, #2 (bash)")


if __name__ == "__main__":
    _ = unittest.main()
