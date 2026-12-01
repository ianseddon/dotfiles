"""Tests for post-review: python3 -m unittest discover -s scripts -p 'test_*.py'."""

import importlib.machinery
import importlib.util
import pathlib
import unittest

_path = pathlib.Path(__file__).with_name("post-review")
_loader = importlib.machinery.SourceFileLoader("post_review", str(_path))
_spec = importlib.util.spec_from_loader("post_review", _loader)
post_review = importlib.util.module_from_spec(_spec)
_loader.exec_module(post_review)

PATCH = """@@ -1,4 +1,5 @@
 import a
-import b
+import c
+import d
 
 export x
\\ No newline at end of file
@@ -20,2 +21,3 @@ function f() {
   keep()
+  add()
   end()"""

HEAD = "a" * 40
FILES = {"src/fonts.ts": post_review.new_side_lines(PATCH), "big.lock": None}


def review(*comments, body="the font loading is the main thing", **extra):
    return {"commit_id": HEAD, "event": "COMMENT", "body": body, "comments": list(comments), **extra}


def problems(value):
    with unittest.TestCase().assertRaises(post_review.Refused) as caught:
        post_review.build_payload(value, FILES, HEAD)
    return caught.exception.problems


class NewSideLines(unittest.TestCase):
    def test_added_and_context_lines_only(self):
        self.assertEqual(post_review.new_side_lines(PATCH), {1, 2, 3, 4, 5, 21, 22, 23})


class BuildPayload(unittest.TestCase):
    def test_line_and_file_comments(self):
        payload = post_review.build_payload(
            review({"path": "src/fonts.ts", "line": 3, "body": "could this use x?"}, {"path": "big.lock", "body": "why?"}),
            FILES,
            HEAD,
        )
        self.assertEqual(
            payload["comments"],
            [
                {"path": "src/fonts.ts", "line": 3, "body": "could this use x?"},
                {"path": "big.lock", "body": "why?"},
            ],
        )
        self.assertEqual(payload["commit_id"], HEAD)
        self.assertEqual(payload["body"], "the font loading is the main thing")

    def test_every_comment_keeps_its_own_line(self):
        # gh's -f/-F fields shifted each line onto the next comment; a JSON
        # payload keeps every field on its own comment.
        payload = post_review.build_payload(
            review(*({"path": "src/fonts.ts", "line": n, "body": f"c{n}"} for n in (2, 4, 22))), FILES, HEAD
        )
        self.assertEqual([(c["line"], c["body"]) for c in payload["comments"]], [(2, "c2"), (4, "c4"), (22, "c22")])

    def test_refuses_lines_the_diff_does_not_show(self):
        found = problems(review({"path": "src/fonts.ts", "line": 10, "body": "hm"}))
        self.assertIn("doesn't show", found[0])

    def test_refuses_files_outside_the_pr(self):
        self.assertIn("doesn't change", problems(review({"path": "other.ts", "line": 1, "body": "hm"}))[0])

    def test_refuses_line_comments_on_files_without_a_patch(self):
        self.assertIn("whole file", problems(review({"path": "big.lock", "line": 1, "body": "hm"}))[0])

    def test_refuses_locations_written_in_text(self):
        for text in ("`src/fonts.ts:5`: this reaches into dist", "(line 27) is this the right layer?", "see #L60"):
            with self.subTest(text=text):
                self.assertIn("line number", problems(review({"path": "src/fonts.ts", "line": 2, "body": text}))[0])
        self.assertIn("body", problems(review(body="`fonts.ts:5` and more"))[0])

    def test_naming_another_file_is_fine(self):
        payload = post_review.build_payload(
            review({"path": "src/fonts.ts", "line": 2, "body": "a comment like the one in `next.config.ts` would help"}),
            FILES,
            HEAD,
        )
        self.assertEqual(len(payload["comments"]), 1)

    def test_refuses_a_stale_head(self):
        self.assertIn("review the new head", problems(review(commit_id="b" * 40))[0])

    def test_refuses_comments_without_a_path(self):
        self.assertIn("review body", problems(review({"body": "overall, nice"}))[0])

    def test_reports_every_problem_at_once(self):
        found = problems(review({"path": "src/fonts.ts", "line": 10, "body": "a"}, {"path": "x.ts", "body": "b"}))
        self.assertEqual(len(found), 2)

    def test_approval_needs_no_text(self):
        payload = post_review.build_payload({"commit_id": HEAD, "event": "APPROVE"}, FILES, HEAD)
        self.assertEqual(payload, {"commit_id": HEAD, "event": "APPROVE", "comments": []})


if __name__ == "__main__":
    unittest.main()
