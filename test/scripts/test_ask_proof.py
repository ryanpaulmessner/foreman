import importlib.util
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location("ask_proof", ROOT / "tools/ask-proof.py")
proof = importlib.util.module_from_spec(spec)
spec.loader.exec_module(proof)


def ask(index, kind="saved", exit=0, request_id=None):
    return dict(index=index, kind=kind, exit=exit,
                request_id=request_id if request_id is not None else f"id-{index}")


def card(index, card_id=None):
    return dict(id=card_id or f"id-{index}", state="pending", question=f"m ask {index} of 3: q?")


class TallyTest(unittest.TestCase):
    def test_every_ask_has_one_card(self):
        counts = proof.tally([ask(1), ask(2, "unknown", 5), ask(3, "queued", 0)],
                             [card(1), card(2), card(3)], 3)
        self.assertTrue(counts["ok"])
        self.assertEqual(counts["kinds"], {"queued": 1, "saved": 1, "unknown": 1})

    def test_a_second_card_for_one_question_is_a_duplicate(self):
        counts = proof.tally([ask(1), ask(2), ask(3)],
                             [card(1), card(2), card(3), card(3, "other-id")], 3)
        self.assertEqual((counts["cards"], counts["duplicates"]), (4, 1))
        self.assertFalse(counts["ok"])

    def test_not_saved_and_unavailable_fail_the_run(self):
        for kind, exit in (("not_saved", 6), ("unavailable", 10)):
            with self.subTest(kind=kind):
                counts = proof.tally([ask(1), ask(2), ask(3, kind, exit)],
                                     [card(1), card(2), card(3)], 3)
                self.assertEqual(counts[kind], 1)
                self.assertFalse(counts["ok"])

    def test_an_ask_without_a_card_or_id_fails_the_run(self):
        counts = proof.tally([ask(1), ask(2), ask(3, request_id="")], [card(1), card(2)], 3)
        self.assertEqual((counts["missing"], counts["without_id"]), (1, 1))
        self.assertFalse(counts["ok"])

    def test_an_exit_code_that_does_not_match_the_kind_fails_the_run(self):
        counts = proof.tally([ask(1), ask(2), ask(3, "saved", 5)], [card(1), card(2), card(3)], 3)
        self.assertEqual(counts["unexpected_exit"], 1)
        self.assertFalse(counts["ok"])


class ExpectedCardsTest(unittest.TestCase):
    def test_a_card_is_expected_only_when_the_result_says_sent_or_queued(self):
        cases = [("saved", None, 1), ("unknown", None, 1), ("refused", "foreman refused command: x", 0),
                 ("token_missing", "FOREMAN_TOKEN_FILE is unset or unreadable; command was not queued", 0),
                 ("token_rejected", "board rejected the token; stop and report; command queued for replay", 1)]
        for kind, message, expected in cases:
            with self.subTest(kind=kind, message=message):
                self.assertEqual(proof.expected_cards(dict(kind=kind, message=message)), expected)


class ParseTest(unittest.TestCase):
    base = ["run", "--token-file", "t", "--database-url", "postgres:///x", "--ticket", "pf-1"]

    def test_the_live_port_needs_allow_live(self):
        with self.assertRaises(SystemExit):
            proof.parse(self.base + ["--url", "http://127.0.0.1:4747"])
        args = proof.parse(self.base + ["--url", "http://127.0.0.1:4747", "--allow-live"])
        self.assertTrue(args.allow_live)

    def test_the_cli_gets_only_this_runs_board(self):
        run = dict(url="http://127.0.0.1:4848", token_file="/t", database_url="postgres:///x",
                   session="ask-proof-1")
        env = proof.cli_env(run)
        self.assertEqual(env["FOREMAN_DATABASE_URL"], "postgres:///x")
        self.assertNotIn("TMUX_PANE", env)
        self.assertNotIn("DATABASE_URL", env)


if __name__ == "__main__":
    unittest.main()
