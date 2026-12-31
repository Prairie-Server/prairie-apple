#!/usr/bin/env python3
"""Tests for check-status-labels.py: python3 scripts/test-check-status-labels.py"""

import importlib.util
import unittest
from pathlib import Path

spec = importlib.util.spec_from_file_location("check", Path(__file__).with_name("check-status-labels.py"))
check = importlib.util.module_from_spec(spec)
spec.loader.exec_module(check)


class StatusLabels(unittest.TestCase):
    def assert_flagged(self, extension, *lines):
        for line in lines:
            with self.subTest(line):
                self.assertEqual(len(check.scan(extension, {"f": line})), 1)

    def assert_fine(self, extension, *lines):
        for line in lines:
            with self.subTest(line):
                self.assertEqual(check.scan(extension, {"f": line}), [])

    def test_kotlin(self):
        self.assert_flagged(
            ".kt",
            "Text(run.status)",
            "Text(\n    text = recording.status,\n)",
            'Text("Status: ${run.status}")',
            'Text(text = run.status ?: "")',
            "text = recording.status.replaceFirstChar { it.uppercase() },",
        )
        self.assert_fine(
            ".kt",
            "Text(recordingStatusLabel(run.status))",
            "Text(uiState.statusMessage)",
            'if (run.status == "completed") Text("Done")',
            "// Text(run.status)",
        )

    def test_swift(self):
        self.assert_flagged(
            ".swift",
            "Text(run.status)",
            r'Text("Status: \(run.status)")',
            r'Text("\(time(run)) · \(run.status)")',
            r'Text("\(run.status.capitalized) · \(name)")',
            'Label(run.status, systemImage: "clock")',
            "Text(run.status!)",
            "Text(run.status.rawValue)",
            r'Text("See // \(run.status)")',
        )
        self.assert_fine(
            ".swift",
            'Label(statusLabel(run.status), systemImage: "clock")',
            'let example = "Text(run.status)"',
        )
        self.assert_fine(".swift", r'Text("\(label(run.status)) · \(name)")', "Text(status)", "Text(run.statusLabel)")

    def test_dart(self):
        self.assert_flagged(
            ".dart",
            "Text(run.status)",
            "Text('Status: ${run.status}')",
            "Text(run.status ?? '')",
            "run.status[0].toUpperCase() + run.status.substring(1)",
        )
        self.assert_fine(".dart", "Text(_statusLabel(run.status))", "Text('${label(run.status)} now')")

    def test_reports_the_line(self):
        self.assertEqual(check.scan(".kt", {"A.kt": "\nText(run.status)\n"}), [("A.kt", 2, "Text(run.status)")])


if __name__ == "__main__":
    unittest.main()
