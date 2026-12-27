import unittest

from tools.progress import classify, render


class ProgressReportTests(unittest.TestCase):
    def setUp(self):
        self.items = [
            {"number": 1, "state": "closed", "labels": [{"name": "phase:1"}], "pull_request": {}},
            {"number": 2, "state": "closed", "labels": [{"name": "phase:1"}], "pull_request": {}},
            {"number": 3, "state": "open", "labels": [{"name": "phase:1"}], "pull_request": {}},
            {"number": 4, "state": "open", "labels": [{"name": "phase:2"}, {"name": "area:duel"}]},
            {"number": 5, "state": "closed", "labels": [{"name": "area:duel"}], "pull_request": {}},
            {"number": 6, "state": "open", "labels": []},
        ]

    def test_groups_and_unique_total(self):
        groups, total = classify(self.items)
        self.assertEqual(total, 6)
        self.assertEqual(groups["phase:1"], {"total": 3, "closed": 2, "prs": 3})
        self.assertEqual(groups["phase:2"], {"total": 1, "closed": 0, "prs": 0})
        self.assertEqual(groups["area:duel"], {"total": 2, "closed": 1, "prs": 1})
        self.assertEqual(groups["unlabelled"], {"total": 1, "closed": 0, "prs": 0})

    def test_render_labels_ratio_as_recorded_not_completion(self):
        groups, total = classify(self.items)
        output = render(groups, total, "example/repo")
        self.assertIn("Percent closed", output)
        self.assertIn("not a project-completion percentage", output)
        self.assertIn("Total unique items recorded: 6.", output)
        self.assertIn("| phase:1 | 3 | 2 | 1 | 66% | 3 |", output)


if __name__ == "__main__":
    unittest.main()
