import subprocess
import unittest
from unittest.mock import patch

from android_release_policy import should_build


class AndroidReleasePolicyTest(unittest.TestCase):
    before = "a" * 40
    head = "b" * 40

    @patch("android_release_policy.subprocess.check_output")
    def test_push_decisions(self, diff):
        ci = b".github/workflows/quality-checks.yml\0.github/workflows/build-apk.yml\0scripts/android_release_policy.py\0scripts/test_android_release_policy.py\0"
        for paths, expected in (
            (ci, False),
            (ci + b"lib/main.dart\0", True),
            (ci + b"README.md\0", True),
            (ci + b"assets/odd\nfile.png\0", True),
            (b"", True),
            (b".github/workflows/build-apk.yml", True),
        ):
            with self.subTest(paths=paths):
                diff.return_value = paths
                self.assertEqual(should_build("push", self.before, self.head), expected)
        self.assertIn("-z", diff.call_args.args[0])
        self.assertIn("--no-renames", diff.call_args.args[0])

    @patch("android_release_policy.subprocess.check_output")
    def test_manual_missing_and_zero_do_not_require_diff(self, diff):
        self.assertTrue(should_build("workflow_dispatch", self.before, self.head))
        for before in ("", "0" * 40, "unknown"):
            self.assertTrue(should_build("push", before, self.head))
        diff.assert_not_called()

    @patch("android_release_policy.subprocess.check_output")
    def test_missing_commit_or_git_failure_keeps_build(self, diff):
        for error in (subprocess.CalledProcessError(128, "git"), OSError()):
            diff.side_effect = error
            self.assertTrue(should_build("push", self.before, self.head))
