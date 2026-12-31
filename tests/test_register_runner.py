"""Exercise the real registration entry point without GitHub, runner or sudo access."""

import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import textwrap
import unittest


SCRIPT = Path(__file__).resolve().parents[1] / "scripts" / "register-runner.sh"
REPO = "owner/private-repo"
PRIVATE = {"full_name": REPO, "private": True, "visibility": "private"}
PUBLIC = {"full_name": REPO, "private": False, "visibility": "public"}
INTERNAL = {"full_name": REPO, "private": True, "visibility": "internal"}

# Every command that can touch GitHub or an installed runner is replaced.
# jq is real: the fake gh uses it to evaluate the script's actual --jq filter.
MOCK = r"""
import json
import os
from pathlib import Path
import subprocess
import sys

kind = Path(sys.argv[0]).name
args = sys.argv[1:]
root = Path(os.environ["MOCK_ROOT"])
log = root / "calls"
events = log.read_text().splitlines() if log.exists() else []


def record(event):
    with log.open("a") as stream:
        stream.write(event + "\n")


if kind == "gh":
    # Wrong host, endpoint, method or unexpected commands must never succeed.
    assert len(args) == 8, args
    assert args[:4] == ["api", "--hostname", "github.com", "--method"], args
    method, endpoint, jq_flag, expression = args[4:]
    assert jq_flag == "--jq", args
    target = "repos/" + os.environ["MOCK_REPO"]
    if method == "GET":
        assert endpoint == target, args
        count = events.count("metadata")
        record("metadata")
        replies = json.loads(os.environ["MOCK_METADATA"])
        reply = replies[min(count, len(replies) - 1)]
    elif method == "POST":
        assert endpoint == target + "/actions/runners/registration-token", args
        record("registration-token")
        reply = json.loads(os.environ["MOCK_TOKEN_REPLY"])
    else:
        raise AssertionError(args)
    if reply == "api-error":
        sys.exit(1)
    raw_json = reply if isinstance(reply, str) else json.dumps(reply)
    result = subprocess.run(["jq", "-r", expression], input=raw_json, text=True)
    sys.exit(result.returncode)

elif kind == "id":
    if args == ["-u"]:
        print(os.environ.get("MOCK_UID", "1000"))
    else:
        assert args == ["-un"], args
        print("fixture-user")
elif kind == "config.sh":
    expected = [
        "--unattended",
        "--url", "https://github.com/" + os.environ["MOCK_REPO"],
        "--token", os.environ["MOCK_EXPECT_TOKEN"],
        "--name", "test-runner",
        "--labels", "test-ubuntu",
        "--work", "_work",
    ]
    # Never record actual arguments or a token.
    assert args == expected or args == expected + ["--replace"]
    record("config:replace" if "--replace" in args else "config:normal")
    if os.environ.get("MOCK_CONFIG_FAIL") == "yes":
        sys.exit(1)
    service = root / "runner" / "svc.sh"
    service.write_text("#!/bin/bash\nexit 99\n")  # must only be invoked via mocked sudo
    service.chmod(0o755)
elif kind == "sudo":
    assert (root / "runner" / "svc.sh").is_file()
    assert args in [
        ["./svc.sh", "install", "fixture-user"], ["./svc.sh", "start"],
        ["./svc.sh", "status"],
    ], args
    record("sudo:" + args[1])
else:
    raise AssertionError(kind)
"""


class RegisterRunnerTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(prefix="mock-runner-")
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.bin = self.root / "bin"
        self.bin.mkdir()
        self.runner = self.root / "runner"
        self.runner.mkdir()
        # Restrict PATH entirely to these commands so neither gh nor sudo can
        # fall through to executables installed on the test machine.
        for name in ("bash", "tr", "jq"):
            executable = shutil.which(name)
            self.assertIsNotNone(executable, f"{name} is required for tests")
            (self.bin / name).symlink_to(executable)
        for name in ("gh", "id", "sudo"):
            self.write_mock(self.bin / name)
        self.write_mock(self.runner / "config.sh")

    def write_mock(self, path):
        path.write_text(f"#!{sys.executable}\n" + textwrap.dedent(MOCK))
        path.chmod(0o755)

    def invoke(
        self,
        *flags,
        metadata=None,
        token_reply=None,
        stdin="",
        expected_token="DUMMY_API",
        repo=REPO,
        label="test-ubuntu",
        uid="1000",
        config_fail=False,
        trace=False,
    ):
        # No inherited credentials, API settings, user home or real PATH.
        env = {
            "PATH": str(self.bin),
            "HOME": str(self.root),
            "RUNNER_NAME": "test-runner",
            "MOCK_ROOT": str(self.root),
            "MOCK_REPO": repo,
            "MOCK_METADATA": json.dumps(metadata if metadata is not None else [PRIVATE]),
            "MOCK_TOKEN_REPLY": json.dumps(
                token_reply if token_reply is not None else {"token": "DUMMY_API"}
            ),
            "MOCK_EXPECT_TOKEN": expected_token,
            "MOCK_UID": uid,
            "MOCK_CONFIG_FAIL": "yes" if config_fail else "no",
            "GH_HOST": "enterprise.invalid",  # must not override github.com
        }
        command = ["bash", "-x", str(SCRIPT)] if trace else [str(SCRIPT)]
        self.result = subprocess.run(
            [*command, *flags, str(self.runner), repo, label],
            env=env,
            input=stdin,
            text=True,
            capture_output=True,
            timeout=15,
        )
        log = self.root / "calls"
        self.calls = log.read_text().splitlines() if log.exists() else []
        self.output = self.result.stdout + self.result.stderr
        self.assertNotIn("DUMMY_API", self.output)
        self.assertNotIn("DUMMY_MANUAL", self.output)
        return self.result

    def assert_registration_refused(self, calls):
        self.assertNotEqual(self.result.returncode, 0, self.output)
        self.assertEqual(self.calls, calls, self.output)
        self.assertIn("registration refused", self.output.lower())
        self.assertNotIn("input hidden", self.output)
        self.assertFalse((self.runner / "svc.sh").exists())

    def assert_success(self, mode="normal"):
        self.assertEqual(self.result.returncode, 0, self.output)
        self.assertEqual(
            self.calls,
            [
                "metadata", "registration-token", "metadata",
                "config:" + mode, "sudo:install", "sudo:start", "sudo:status",
            ],
        )

    def test_private_registration_does_not_replace_by_default(self):
        self.invoke()
        self.assert_success()
        self.assertNotIn("--replace", self.output)

    def test_shell_tracing_does_not_reveal_token(self):
        self.invoke(trace=True)
        self.assert_success()

    def test_explicit_replace(self):
        self.invoke("--replace")
        self.assert_success("replace")
        self.assertIn("Explicit --replace requested", self.output)

    def test_dry_run_private_without_token_or_service_changes(self):
        self.invoke("--dry-run")
        self.assertEqual(self.result.returncode, 0, self.output)
        self.assertEqual(self.calls, ["metadata"])
        self.assertIn("registration-token", self.output)
        self.assertIn("Dry-run complete", self.output)
        self.assertNotIn("--replace", self.output)
        self.assertFalse((self.runner / "svc.sh").exists())

    def test_dry_run_replace_flags_in_both_orders(self):
        for flags in (("--replace", "--dry-run"), ("--dry-run", "--replace")):
            with self.subTest(flags=flags):
                self.invoke(*flags)
                self.assertEqual(self.result.returncode, 0, self.output)
                self.assertEqual(self.calls, ["metadata"])
                self.assertIn("--replace", self.output)
                (self.root / "calls").unlink()

    def test_public_refused_before_token(self):
        self.invoke(metadata=[PUBLIC])
        self.assert_registration_refused(["metadata"])

    def test_public_dry_run_and_replace_refused(self):
        self.invoke("--dry-run", "--replace", metadata=[PUBLIC])
        self.assert_registration_refused(["metadata"])

    def test_internal_refused_even_when_private_flag_true(self):
        self.invoke(metadata=[INTERNAL])
        self.assert_registration_refused(["metadata"])

    def test_unknown_missing_or_inconsistent_visibility_refused(self):
        for reply in (
            {"full_name": REPO, "private": True},
            {"full_name": REPO, "visibility": "private"},
            {"full_name": REPO, "private": "true", "visibility": "private"},
            {"full_name": REPO, "private": False, "visibility": "private"},
            {"full_name": REPO, "private": True, "visibility": "unknown"},
            {"private": True, "visibility": "private"},
            {},
        ):
            with self.subTest(reply=reply):
                self.invoke(metadata=[reply])
                self.assert_registration_refused(["metadata"])
                (self.root / "calls").unlink()

    def test_mismatched_canonical_repo_refused(self):
        self.invoke(metadata=[dict(PRIVATE, full_name="owner/different")])
        self.assert_registration_refused(["metadata"])

    def test_canonical_repo_case_is_not_significant(self):
        self.invoke(metadata=[dict(PRIVATE, full_name="Owner/Private-Repo")])
        self.assert_success()

    def test_malformed_metadata_refused(self):
        self.invoke(metadata=["not JSON"])
        self.assert_registration_refused(["metadata"])

    def test_missing_gh_refused_without_manual_token_fallback(self):
        (self.bin / "gh").unlink()
        self.invoke(stdin="DUMMY_MANUAL\n")
        self.assert_registration_refused([])

    def test_metadata_api_error_refused_without_manual_token_fallback(self):
        self.invoke(metadata=["api-error"], stdin="DUMMY_MANUAL\n")
        self.assert_registration_refused(["metadata"])

    def test_manual_token_allowed_only_after_metadata_proof(self):
        self.invoke(
            token_reply="api-error", stdin="DUMMY_MANUAL\n", expected_token="DUMMY_MANUAL"
        )
        self.assert_success()

    def test_missing_token_never_configures_or_starts_service(self):
        self.invoke(token_reply={"token": None})
        self.assertNotEqual(self.result.returncode, 0, self.output)
        self.assertEqual(self.calls, ["metadata", "registration-token"])
        self.assertIn("No registration token", self.output)
        self.assertFalse((self.runner / "svc.sh").exists())

    def test_visibility_changes_after_token_never_configures(self):
        self.invoke("--replace", metadata=[PRIVATE, PUBLIC])
        self.assert_registration_refused(["metadata", "registration-token", "metadata"])

    def test_metadata_unavailable_after_manual_token_never_configures(self):
        self.invoke(
            metadata=[PRIVATE, "api-error"], token_reply="api-error",
            stdin="DUMMY_MANUAL\n", expected_token="DUMMY_MANUAL",
        )
        self.assertNotEqual(self.result.returncode, 0, self.output)
        self.assertEqual(self.calls, ["metadata", "registration-token", "metadata"])
        self.assertIn("registration refused", self.output)
        self.assertFalse((self.runner / "svc.sh").exists())

    def test_existing_local_configuration_never_overwritten(self):
        for marker in (".runner", ".credentials", ".credentials_rsaparams", ".service"):
            for flags in ((), ("--replace",)):
                with self.subTest(marker=marker, flags=flags):
                    path = self.runner / marker
                    path.write_text("synthetic fixture")
                    self.invoke(*flags)
                    self.assert_registration_refused([])
                    self.assertEqual(path.read_text(), "synthetic fixture")
                    path.unlink()

    def test_config_failure_never_starts_service_or_retries_with_replace(self):
        self.invoke(config_fail=True)
        self.assertNotEqual(self.result.returncode, 0, self.output)
        self.assertEqual(
            self.calls, ["metadata", "registration-token", "metadata", "config:normal"]
        )
        self.assertFalse((self.runner / "svc.sh").exists())

    def test_unknown_flag_rejected_before_api_call(self):
        self.invoke("--unknown")
        self.assertEqual(self.result.returncode, 2, self.output)
        self.assertEqual(self.calls, [])

    def test_invalid_repo_rejected_before_api_call(self):
        self.invoke(repo="owner/repo/extra")
        self.assertEqual(self.result.returncode, 2, self.output)
        self.assertEqual(self.calls, [])

    def test_invalid_label_rejected_before_api_call(self):
        self.invoke(label="bad label")
        self.assertEqual(self.result.returncode, 2, self.output)
        self.assertEqual(self.calls, [])

    def test_root_rejected_before_api_call(self):
        self.invoke(uid="0")
        self.assertNotEqual(self.result.returncode, 0, self.output)
        self.assertEqual(self.calls, [])


if __name__ == "__main__":
    unittest.main()
