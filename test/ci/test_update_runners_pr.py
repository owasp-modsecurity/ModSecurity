#!/usr/bin/env python3
"""Exercise the runner PR publisher with local Git and a stateful gh double.

No GitHub credentials or network access are used. The production shell script
runs unchanged; Git uses an isolated bare repository over the file transport.
"""

import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / ".github/scripts/update-runners-pr.sh"
REPOSITORY = "example/ModSecurity"
BRANCH = "bot/update-runners/main"
MARKER = "<!-- modsecurity-runner-update:withdrawn -->"
TITLE = "ci: update the runners: add macos-27"
VS2026 = "windows-2025-vs2026"
MATRIX = """linux:
  - ubuntu-24.04
  - ubuntu-26.04
pcre1:
  - ubuntu-24.04
macos:
  - macos-15
  - macos-26
windows:
  - windows-2022
ignore:
  - windows-2025
pinned:
  - ubuntu-22.04
"""
CHANGES = "- add macos-27: https://github.com/actions/runner-images\n"

# Only the API/CLI operations used by the publisher are implemented. An
# unexpected operation fails, rather than silently reaching the real gh.
MOCK_GH = r'''
import json
import os
from pathlib import Path
import sys

path = Path(os.environ["MOCK_GH_STATE"])
state = json.loads(path.read_text())
args = sys.argv[1:]
state["calls"].append(args)

def save():
    path.write_text(json.dumps(state))

def option(name, default=None):
    return args[args.index(name) + 1] if name in args else default

def fail(operation):
    if state.get("fail") == operation:
        save()
        print("simulated " + operation + " failure", file=sys.stderr)
        sys.exit(1)

def pull_requests(fields):
    # GitHub filters by the owner and the name of the head branch, not by the
    # repository, and lists the newest pull request first.
    owner, branch = fields["head"].split(":")
    prs = [p for p in state["prs"] if p["state"] == fields["state"]
           and p["base"]["ref"] == fields["base"]
           and p["head"]["ref"] == branch
           and p["head"]["repo"]["full_name"].split("/")[0] == owner]
    return sorted(prs, key=lambda p: -p["number"])

save()
if args[:2] == ["pr", "create"]:
    fail("create")
    number = max((p["number"] for p in state["prs"]), default=0) + 1
    pr = {
        "number": number, "state": "open", "merged_at": None,
        "title": option("--title"),
        "body": Path(option("--body-file")).read_text(),
        "user": {"login": "github-actions[bot]"},
        "head": {"ref": option("--head"), "repo": {"full_name": os.environ["GITHUB_REPOSITORY"]}},
        "base": {"ref": option("--base"), "repo": {"full_name": os.environ["GITHUB_REPOSITORY"]}},
        "html_url": "https://github.com/example/ModSecurity/pull/" + str(number),
    }
    state["prs"].append(pr)
    save()
    print(pr["html_url"])
elif args and args[0] == "api":
    method = option("-X", "GET")
    endpoint = next((a for a in args if a.startswith("repos/")), "")
    if endpoint == "repos/" + os.environ["GITHUB_REPOSITORY"] + "/pulls":
        if option("--method") != "GET" or "--paginate" not in args or option("--jq") != ".[]":
            sys.exit("unexpected pull request lookup")
        fields = dict(args[i + 1].split("=", 1) for i, arg in enumerate(args) if arg == "-f")
        fail(fields["state"] + "_list")
        for pr in pull_requests(fields):
            print(json.dumps(pr))
        sys.exit(0)
    event_prefix = "repos/" + os.environ["GITHUB_REPOSITORY"] + "/issues/"
    if endpoint.startswith(event_prefix) and endpoint.endswith("/events?per_page=100"):
        if method != "GET" or "--paginate" not in args or "--slurp" not in args:
            sys.exit("event lookup must fetch all pages")
        fail("events")
        number = int(endpoint[len(event_prefix):].split("/", 1)[0])
        pr = next(p for p in state["prs"] if p["number"] == number)
        print(json.dumps(pr.get("event_pages", [[]])))
        sys.exit(0)
    prefix = "repos/" + os.environ["GITHUB_REPOSITORY"] + "/pulls/"
    if not endpoint.startswith(prefix):
        sys.exit("unexpected API endpoint")
    number = int(endpoint[len(prefix):])
    pr = next(p for p in state["prs"] if p["number"] == number)
    if method == "GET":
        fail("get")
        print(json.dumps(pr))
    elif method == "PATCH":
        fail("patch")
        for i, arg in enumerate(args):
            if arg in ("-f", "-F"):
                key, value = args[i + 1].split("=", 1)
                pr[key] = Path(value[1:]).read_text() if arg == "-F" and value.startswith("@") else value
        save()
        print(pr["html_url"])
    else:
        sys.exit("unexpected API method")
else:
    sys.exit("unexpected gh invocation: " + repr(args))
'''


@unittest.skipUnless(shutil.which("git") and shutil.which("jq"), "git and jq are required")
class RunnerPullRequestTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(prefix="runner-pr-")
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        self.remote = self.root / "remote.git"
        self.seed = self.root / "seed"
        self.seed.mkdir()
        self.run_git(self.root, "init", "--bare", str(self.remote))
        self.run_git(self.seed, "init", "-b", "main")
        self.run_git(self.seed, "config", "user.name", "Runner tests")
        self.run_git(self.seed, "config", "user.email", "runner-tests@example.invalid")
        (self.seed / ".github").mkdir()
        self.matrix(self.seed).write_text(MATRIX)
        (self.seed / "README.md").write_text("Fixture repository\n")
        self.run_git(self.seed, "add", ".")
        self.run_git(self.seed, "commit", "-m", "baseline")
        self.run_git(self.seed, "remote", "add", "origin", str(self.remote))
        self.run_git(self.seed, "push", "origin", "main")
        self.state_path = self.root / "gh-state.json"
        self.save_state({"prs": [], "calls": [], "fail": None})
        self.bin = self.root / "bin"
        self.bin.mkdir()
        mock = self.bin / "gh"
        mock.write_text("#!" + sys.executable + "\n" + MOCK_GH)
        mock.chmod(0o755)
        self.clones = 0

    @staticmethod
    def run_git(directory, *args):
        return subprocess.run(
            ["git", *args], cwd=directory, text=True, capture_output=True,
            check=True, timeout=20,
        ).stdout.strip()

    @staticmethod
    def matrix(directory):
        return directory / ".github/runner-matrix.yml"

    def save_state(self, state):
        self.state_path.write_text(json.dumps(state))

    def state(self):
        return json.loads(self.state_path.read_text())

    def set_failure(self, failure):
        state = self.state()
        state["fail"] = failure
        self.save_state(state)

    def proposal(self, **overrides):
        pr = {
            "number": 42, "title": TITLE, "body": "Original proposal\n",
            "state": "open", "merged_at": None,
            "user": {"login": "github-actions[bot]"},
            "head": {"ref": BRANCH, "repo": {"full_name": REPOSITORY}},
            "base": {"ref": "main", "repo": {"full_name": REPOSITORY}},
            "html_url": "https://github.com/example/ModSecurity/pull/42",
        }
        pr.update(overrides)
        state = self.state()
        state["prs"].append(pr)
        self.save_state(state)
        return pr

    def checkout(self, changes=False, base="main"):
        self.clones += 1
        directory = self.root / ("checkout-" + str(self.clones))
        self.run_git(self.root, "clone", "--depth=1", "--branch", base, self.remote.as_uri(), str(directory))
        if changes:
            self.matrix(directory).write_text(
                self.matrix(directory).read_text().replace("  - macos-26\n", "  - macos-26\n  - macos-27\n")
            )
        return directory

    def publish(self, directory, outcome="success", changes=CHANGES, day=13, base="main"):
        temp = directory / "runner-temp"
        temp.mkdir(exist_ok=True)
        change_file = temp / "changes.md"
        if changes is not None:
            change_file.write_text(changes)
        env = os.environ.copy()
        env.update({
            "PATH": str(self.bin) + os.pathsep + env["PATH"],
            "MOCK_GH_STATE": str(self.state_path),
            "RUNNER_TEMP": str(temp), "GH_TOKEN": "local-test-token",
            "GH_REPO": REPOSITORY, "GITHUB_REPOSITORY": REPOSITORY,
            "GITHUB_SERVER_URL": "https://github.com", "GITHUB_RUN_ID": "123",
            "BASE": base, "BRANCH": "bot/update-runners/" + base,
            "GIT_AUTHOR_DATE": f"2026-12-{day:02d}T12:00:00Z",
            "GIT_COMMITTER_DATE": f"2026-12-{day:02d}T12:00:00Z",
        })
        return subprocess.run(
            ["bash", str(SCRIPT), str(change_file), outcome], cwd=directory,
            env=env, text=True, capture_output=True, timeout=20,
        )

    def assert_ok(self, result):
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

    def branch_sha(self):
        return self.run_git(self.root, "--git-dir=" + str(self.remote), "show-ref", "--verify", "--hash", "refs/heads/" + BRANCH)

    def assert_no_branch(self):
        refs = self.run_git(self.root, "--git-dir=" + str(self.remote), "for-each-ref", "refs/heads/" + BRANCH)
        self.assertEqual(refs, "")

    def test_success_without_diff_withdraws_stale_bot_proposal_atomically(self):
        # A proposed addition and a later ignore entry merge without conflict.
        # The second reconciliation must still withdraw the now-invalid PR.
        first = self.checkout(changes=True)
        self.assert_ok(self.publish(first))
        old_sha = self.branch_sha()
        self.matrix(self.seed).write_text(MATRIX.replace("ignore:\n", "ignore:\n  - macos-27\n"))
        self.run_git(self.seed, "commit", "-am", "ignore proposed runner")
        self.run_git(self.seed, "push", "origin", "main")
        self.assert_ok(self.publish(self.checkout(), changes=""))
        state = self.state()
        pr = state["prs"][0]
        self.assertEqual(pr["state"], "closed")
        self.assertIn(MARKER, pr["body"])
        self.assertIn("Changes to", pr["body"])
        self.assertEqual(self.branch_sha(), old_sha)
        patches = [c for c in state["calls"] if c[:3] == ["api", "-X", "PATCH"]]
        self.assertEqual(len(patches), 1)
        self.assertIn("state=closed", patches[0])
        self.assertTrue(any(c.startswith("body=@") for c in patches[0]))

    def test_failed_update_without_diff_does_not_query_or_close_pr(self):
        self.proposal()
        self.assert_ok(self.publish(self.checkout(), outcome="failure", changes=""))
        self.assertEqual(self.state()["prs"][0]["state"], "open")
        self.assertEqual(self.state()["calls"], [])

    def test_success_without_diff_and_without_pr_is_noop(self):
        self.assert_ok(self.publish(self.checkout(), changes=""))
        self.assertEqual(self.state()["prs"], [])
        self.assertEqual(len(self.state()["calls"]), 1)
        self.assert_no_branch()

    def test_withdrawal_preserves_human_and_cross_repository_proposals(self):
        for changes in (
            {"user": {"login": "maintainer"}},
            {"head": {"ref": BRANCH, "repo": {"full_name": "someone/ModSecurity"}}},
            {"base": {"ref": "main", "repo": {"full_name": "someone/ModSecurity"}}},
        ):
            with self.subTest(changes=changes):
                self.save_state({"prs": [], "calls": [], "fail": None})
                self.proposal(**changes)
                self.assert_ok(self.publish(self.checkout(), changes=""))
                self.assertEqual(self.state()["prs"][0]["state"], "open")
                self.assertFalse(any("PATCH" in c for c in self.state()["calls"]))

    # A branch of the same name in a fork, or in another repository of the
    # same owner
    FORKS = ("someone/ModSecurity", "example/renamed-fork")

    def forked_proposals(self, **overrides):
        for number, source in enumerate(self.FORKS, 50):
            self.proposal(number=number, user={"login": "someone"},
                          head={"ref": BRANCH, "repo": {"full_name": source}}, **overrides)

    def test_fork_proposal_does_not_hold_back_the_withdrawal(self):
        self.proposal()
        self.forked_proposals()
        self.assert_ok(self.publish(self.checkout(), changes=""))
        self.assertEqual([p["state"] for p in self.state()["prs"]], ["closed", "open", "open"])

    def test_fork_proposal_does_not_hold_back_the_update(self):
        self.proposal(title="Previous title")
        self.forked_proposals(title="Fork title")
        self.assert_ok(self.publish(self.checkout(changes=True)))
        self.assertEqual([p["title"] for p in self.state()["prs"]], [TITLE, "Fork title", "Fork title"])

    def test_closed_fork_proposal_is_not_a_rejection(self):
        self.forked_proposals(state="closed")
        self.assert_ok(self.publish(self.checkout(changes=True)))
        self.assertEqual([p["state"] for p in self.state()["prs"]], ["closed", "closed", "open"])

    def test_merged_proposal_is_not_a_rejection(self):
        self.proposal(state="closed", merged_at="2026-07-01T00:00:00Z")
        self.assert_ok(self.publish(self.checkout(changes=True)))
        self.assertEqual([p["state"] for p in self.state()["prs"]], ["closed", "open"])

    def test_proposal_of_a_maintainer_is_not_overwritten(self):
        self.proposal(user={"login": "maintainer"}, title="Maintainer title")
        result = self.publish(self.checkout(changes=True))
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("refusing to overwrite it", result.stdout)
        self.assertEqual(self.state()["prs"][0]["title"], "Maintainer title")
        self.assert_no_branch()

    def test_manual_rejection_still_suppresses_identical_proposal(self):
        self.proposal(state="closed", body="Maintainer declined this change")
        self.assert_ok(self.publish(self.checkout(changes=True)))
        self.assertEqual(len(self.state()["prs"]), 1)
        self.assert_no_branch()

    def test_automatic_withdrawal_allows_identical_proposal_again(self):
        self.proposal(state="closed", body="Original proposal\n" + MARKER, event_pages=[[
            {"event": "closed", "created_at": "2026-12-10T12:00:00Z", "actor": {"login": "maintainer"}},
        ], [
            {"event": "closed", "created_at": "2026-12-12T12:00:00Z", "actor": {"login": "github-actions[bot]"}},
        ]])
        self.assert_ok(self.publish(self.checkout(changes=True)))
        self.assertEqual([p["state"] for p in self.state()["prs"]], ["closed", "open"])
        self.assertNotIn(MARKER, self.state()["prs"][1]["body"])
        self.assertTrue(self.branch_sha())

    def test_withdrawal_marker_does_not_override_later_manual_rejection(self):
        # Reverse page order deliberately: timestamps, not array order,
        # determine which close is newest.
        self.proposal(state="closed", body="Original proposal\n" + MARKER, event_pages=[[
            {"event": "closed", "created_at": "2026-12-12T12:00:00Z", "actor": {"login": "maintainer"}},
        ], [
            {"event": "closed", "created_at": "2026-12-10T12:00:00Z", "actor": {"login": "github-actions[bot]"}},
            {"event": "reopened", "created_at": "2026-12-11T12:00:00Z", "actor": {"login": "maintainer"}},
        ]])
        self.assert_ok(self.publish(self.checkout(changes=True)))
        self.assertEqual(len(self.state()["prs"]), 1)
        self.assert_no_branch()

    def test_unknown_latest_close_keeps_rejection(self):
        for latest in ([], [{"event": "closed", "created_at": "2026-12-12T12:00:00Z", "actor": None}]):
            with self.subTest(latest=latest):
                self.save_state({"prs": [], "calls": [], "fail": None})
                self.proposal(state="closed", body=MARKER, event_pages=[latest])
                self.assert_ok(self.publish(self.checkout(changes=True)))
                self.assertEqual(len(self.state()["prs"]), 1)
                self.assert_no_branch()

    def test_marked_proposal_event_lookup_failure_stops_before_push(self):
        self.proposal(state="closed", body=MARKER)
        self.set_failure("events")
        result = self.publish(self.checkout(changes=True))
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Could not read the close events", result.stdout)
        self.assertEqual(len(self.state()["prs"]), 1)
        self.assert_no_branch()

    def test_creates_pr_with_only_the_runner_matrix_change(self):
        self.assert_ok(self.publish(self.checkout(changes=True)))
        pr = self.state()["prs"][0]
        self.assertEqual(pr["title"], TITLE)
        self.assertIn(CHANGES.strip(), pr["body"])
        self.assertEqual(pr["head"]["ref"], BRANCH)
        self.assertEqual(pr["base"]["ref"], "main")
        files = self.run_git(self.root, "--git-dir=" + str(self.remote), "diff", "--name-only", "main", BRANCH)
        self.assertEqual(files, ".github/runner-matrix.yml")

    def test_branches_have_proposals_of_their_own(self):
        self.run_git(self.seed, "push", "origin", "main:v2/master")
        for base in ("main", "v2/master"):
            self.assert_ok(self.publish(self.checkout(changes=True, base=base), base=base))
        self.assertEqual(
            [(p["title"], p["base"]["ref"], p["head"]["ref"]) for p in self.state()["prs"]],
            [(TITLE, "main", BRANCH),
             (TITLE.replace("ci:", "ci(v2):"), "v2/master", "bot/update-runners/v2/master")],
        )
        self.assertIn("on `v2/master`:", self.state()["prs"][1]["body"])
        # nothing to do on one branch withdraws only its own proposal
        self.assert_ok(self.publish(self.checkout(base="v2/master"), changes="", base="v2/master"))
        self.assertEqual([p["state"] for p in self.state()["prs"]], ["open", "closed"])

    def test_quoted_names_and_comments_are_published(self):
        for line in ('"macos-15"', "'macos-15'", "macos-15  # old", VS2026):
            with self.subTest(line=line):
                self.save_state({"prs": [], "calls": [], "fail": None})
                label = line.split()[0].strip("\"'")
                self.matrix(self.seed).write_text(MATRIX.replace("  - macos-15\n", "  - " + line + "\n"))
                self.run_git(self.seed, "commit", "-am", "write the name as " + line)
                self.run_git(self.seed, "push", "origin", "main")
                directory = self.checkout()
                self.matrix(directory).write_text(MATRIX.replace("  - macos-15\n", ""))
                self.assert_ok(self.publish(
                    directory, changes="- drop " + label + " (removed): https://github.com/actions/runner-images\n"
                ))
                self.assertEqual(self.state()["prs"][0]["title"], "ci: update the runners: drop " + label)

    def test_updates_existing_open_proposal(self):
        self.proposal(title="Previous title", body="Previous body")
        self.assert_ok(self.publish(self.checkout(changes=True)))
        self.assertEqual(len(self.state()["prs"]), 1)
        self.assertEqual(self.state()["prs"][0]["title"], TITLE)
        self.assertIn(CHANGES.strip(), self.state()["prs"][0]["body"])
        self.assertFalse(any(c[:2] == ["pr", "create"] for c in self.state()["calls"]))

    def test_repeat_does_not_rewrite_identical_branch(self):
        self.assert_ok(self.publish(self.checkout(changes=True), day=13))
        first_sha = self.branch_sha()
        result = self.publish(self.checkout(changes=True), day=14)
        self.assert_ok(result)
        self.assertIn("already holds this update", result.stdout)
        self.assertEqual(self.branch_sha(), first_sha)
        self.assertEqual(len(self.state()["prs"]), 1)

    def test_rebuilds_proposal_on_changed_base(self):
        self.assert_ok(self.publish(self.checkout(changes=True)))
        first_sha = self.branch_sha()
        (self.seed / "README.md").write_text("Updated base\n")
        self.run_git(self.seed, "commit", "-am", "advance base")
        self.run_git(self.seed, "push", "origin", "main")
        self.assert_ok(self.publish(self.checkout(changes=True), day=14))
        self.assertNotEqual(self.branch_sha(), first_sha)
        parent = self.run_git(self.root, "--git-dir=" + str(self.remote), "rev-parse", BRANCH + "^")
        self.assertEqual(parent, self.run_git(self.seed, "rev-parse", "HEAD"))

    def test_rejects_mismatched_malformed_missing_and_extra_changes(self):
        for kind in ("mismatch", "malformed", "missing", "extra_file", "extra_line"):
            with self.subTest(kind=kind):
                directory = self.checkout(changes=True)
                changes = CHANGES
                if kind == "mismatch":
                    changes = CHANGES.replace("macos-27", "macos-28")
                elif kind == "malformed":
                    changes = CHANGES + "unexpected extra text\n"
                elif kind == "missing":
                    changes = None
                elif kind == "extra_file":
                    (directory / "README.md").write_text("Unexpected change\n")
                elif kind == "extra_line":
                    with self.matrix(directory).open("a") as output:
                        output.write("# Unexpected comment\n")
                result = self.publish(directory, changes=changes)
                self.assertNotEqual(result.returncode, 0, result.stdout)
                self.assertEqual(self.state()["calls"], [])
                self.assert_no_branch()

    def test_withdrawal_api_failures_fail_without_closing_pr(self):
        self.proposal()
        for failure in ("open_list", "get", "patch"):
            with self.subTest(failure=failure):
                self.set_failure(failure)
                result = self.publish(self.checkout(), changes="")
                self.assertNotEqual(result.returncode, 0)
                self.assertEqual(self.state()["prs"][0]["state"], "open")
                self.assertNotIn(MARKER, self.state()["prs"][0]["body"])

    def test_closed_pr_lookup_failure_stops_before_push(self):
        self.set_failure("closed_list")
        self.assertNotEqual(self.publish(self.checkout(changes=True)).returncode, 0)
        self.assert_no_branch()

    def test_create_failure_is_reported_after_push(self):
        self.set_failure("create")
        result = self.publish(self.checkout(changes=True))
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Could not open the pull request", result.stdout)
        self.assertEqual(self.state()["prs"], [])
        self.assertTrue(self.branch_sha())

    def test_update_api_failure_is_reported(self):
        self.proposal()
        self.set_failure("patch")
        result = self.publish(self.checkout(changes=True))
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Could not update the title and description", result.stdout)
        self.assertEqual(self.state()["prs"][0]["body"], "Original proposal\n")

    def test_partial_success_is_published_after_another_list_failed(self):
        self.assert_ok(self.publish(self.checkout(changes=True), outcome="failure"))
        self.assertEqual(self.state()["prs"][0]["state"], "open")
        self.assertEqual(self.state()["prs"][0]["title"], TITLE)


if __name__ == "__main__":
    unittest.main()
