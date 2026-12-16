"""Offline regression tests for the runner lifecycle updater.

The fixtures use the documented runner-images Markdown/announcement formats.
A local gh stub serves them; the tests never call GitHub or change a checkout.
They need Mike Farah's yq, like the updater.
"""

import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest


REPOSITORY = Path(__file__).resolve().parents[2]
UPDATER = REPOSITORY / ".github" / "scripts" / "update-runners.sh"
ANNOUNCEMENT_URL = "https://github.com/actions/runner-images/issues/20000"
DEFAULT_LISTS = {
    "linux": ["ubuntu-24.04", "ubuntu-26.04"],
    "pcre1": ["ubuntu-24.04"],
    "macos": ["macos-15", "macos-26"],
    "windows": ["windows-2022"],
    "ignore": ["windows-2025"],
    "pinned": ["ubuntu-22.04"],
}
README_URL = "https://github.com/actions/runner-images/blob/main/images/{}.md"
VS2026 = "windows-2025-vs2026"
# The announcement of actions/runner-images#15373, up to its check lists
VS2026_TITLE = (
    "[Windows] Visual Studio 2027 are now available; "
    "Visual Studio 2026 labels begin deprecation in December"
)
VS2026_BODY = """\
### Breaking changes

Windows Server 2025 and Windows 11 Arm64 images have been upgraded to Visual Studio 2027 and are now available.

The Visual Studio 2026 image labels `windows-2025-vs2026` and `windows-11-vs2026-arm` will begin deprecation on December 1, 2026. No label updates required to use the corresponding Visual Studio 2027 images\x20

### Possible impact

Workflows that continue to use `windows-2025-vs2026` or `windows-11-vs2026-arm` will be affected by the deprecation.\x20
Migrate to the corresponding Visual Studio 2027 label before the deprecation begins:

`windows-latest`
`windows-2025`
`windows-11-arm`
"""
DEFAULT_IMAGES = (
    "ubuntu-22.04",
    "ubuntu-24.04",
    "ubuntu-26.04",
    "macos-15",
    "macos-26",
    "windows-2022",
    "windows-2025",
)


def catalog(extra=(), removed=(), statuses=None, badges=None, badge_column=False, aliases=None):
    """Build a small Available Images table, including its reference links.

    badges holds the Markdown of more badges, which stand beside the name of
    the image or, as in 2025, in a column at the end. aliases names a second
    label in the row of an image.
    """
    statuses = statuses or {}
    badges = badges or {}
    aliases = aliases or {}
    labels = [label for label in (*DEFAULT_IMAGES, *extra) if label not in removed]
    rows = [
        "# GitHub Actions Runner Images",
        "",
        "## Available Images",
        "",
        "| Image | Architecture | YAML Label | Included Software |",
        "| --- | --- | --- | --- |",
    ]
    tick = chr(96)
    for label in labels:
        badge = ""
        status = statuses.get(label)
        if status:
            badge = " ![{}](https://img.shields.io/badge/{}-yellow)".format(
                status, status
            )
            if status == "deprecated":
                badge = " [{}]({})".format(badge.strip(), ANNOUNCEMENT_URL)
        if label in badges and not badge_column:
            badge = " " + badges[label]
        names = [label] + ([aliases[label]] if label in aliases else [])
        rows.append(
            "| {}{} | x64 | {} | [{}] |{}".format(
                label, badge, " or ".join(tick + name + tick for name in names), label,
                " {} |".format(badges.get(label, "")) if badge_column else "",
            )
        )
    rows.extend(
        "[{}]: {}".format(label, README_URL.format(label)) for label in labels
    )
    rows.extend(("", "## Announcements", ""))
    return "\n".join(rows)


def announcement(title, body=None):
    return json.dumps([{"html_url": ANNOUNCEMENT_URL, "title": title, "body": body}])


class UpdateRunnersTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        missing = [tool for tool in ("bash", "jq", "yq") if not shutil.which(tool)]
        if missing:
            raise RuntimeError("Missing test tools: " + ", ".join(missing))

    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(prefix="runner-update-")
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        scripts = self.root / ".github" / "scripts"
        workflows = self.root / ".github" / "workflows"
        scripts.mkdir(parents=True)
        workflows.mkdir()
        shutil.copyfile(UPDATER, scripts / UPDATER.name)
        self.workflow = workflows / "ci.yml"
        self.write_workflow("runs-on: ubuntu-22.04")
        self.matrix = self.root / ".github" / "runner-matrix.yml"
        self.changes = self.root / "changes.md"
        self.readme = self.root / "runner-images.md"
        self.announcements = self.root / "announcements.json"
        self.calls = self.root / "gh-calls.txt"
        self.readme.write_text(catalog(), encoding="utf-8")
        self.announcements.write_text("[]", encoding="utf-8")
        self.calls.write_text("", encoding="utf-8")
        self.write_matrix()

        binaries = self.root / "bin"
        binaries.mkdir()
        gh = binaries / "gh"
        gh.write_text(
            """#!/usr/bin/env bash
set -eu
printf '%s\\n' "$*" >> "$UPDATER_TEST_CALLS"
if [[ "$*" == *repos/actions/runner-images/readme* ]]; then
  [[ "$UPDATER_TEST_FAIL" != readme ]] || exit 1
  cat "$UPDATER_TEST_README"
elif [[ "$*" == *repos/actions/runner-images/issues?* ]]; then
  [[ "$UPDATER_TEST_FAIL" != announcements ]] || exit 1
  while [[ "$1" != --jq ]]; do shift; done
  jq -r "$2" "$UPDATER_TEST_ANNOUNCEMENTS"
else
  echo "Unexpected gh call" >&2
  exit 2
fi
""",
            encoding="utf-8",
        )
        gh.chmod(0o755)
        self.environment = dict(
            os.environ,
            PATH=str(binaries) + os.pathsep + os.environ.get("PATH", ""),
            TMPDIR=str(self.root),
            UPDATER_TEST_README=str(self.readme),
            UPDATER_TEST_ANNOUNCEMENTS=str(self.announcements),
            UPDATER_TEST_CALLS=str(self.calls),
            UPDATER_TEST_FAIL="",
        )

    def write_workflow(self, runner):
        self.workflow.write_text(
            "on: push\njobs:\n  legacy:\n    " + runner + "\n", encoding="utf-8"
        )

    def write_matrix(self, **overrides):
        lists = {key: list(values) for key, values in DEFAULT_LISTS.items()}
        lists.update(overrides)
        lines = ["# Runner lists used by the offline test."]
        for key, values in lists.items():
            if values is None:
                continue
            lines.append(key + ":")
            lines.extend("  - " + value for value in values)
        self.original = "\n".join(lines) + "\n"
        self.matrix.write_text(self.original, encoding="utf-8")

    def run_updater(self, *checkout, api_failure=""):
        self.calls.write_text("", encoding="utf-8")
        environment = dict(self.environment, UPDATER_TEST_FAIL=api_failure)
        return subprocess.run(
            ["bash", str(self.root / ".github" / "scripts" / UPDATER.name),
             str(self.changes), *checkout],
            cwd=self.root,
            env=environment,
            capture_output=True,
            text=True,
            timeout=20,
            check=False,
        )

    def result_lists(self):
        result = subprocess.run(
            ["yq", "-o=json", "-I=0", ".", str(self.matrix)],
            capture_output=True, text=True, timeout=20, check=True,
        )
        return json.loads(result.stdout)

    def assert_valid_matrix(self):
        lists = self.result_lists()
        for key in ("linux", "pcre1", "macos", "windows"):
            self.assertTrue(lists[key], key)
            self.assertEqual(len(lists[key]), len(set(lists[key])), key)
        self.assertLessEqual(set(lists["pcre1"]), set(lists["linux"]))
        return lists

    def assert_no_changes(self):
        self.assertEqual(self.matrix.read_text(encoding="utf-8"), self.original)
        self.assertEqual(self.changes.read_text(encoding="utf-8"), "")

    def test_current_images_ignored_and_older_images_stay_unchanged(self):
        result = self.run_updater()
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assert_no_changes()
        self.assert_valid_matrix()

    def test_new_ga_images_are_added_without_extending_pcre1(self):
        self.readme.write_text(
            catalog(extra=("ubuntu-28.04", "macos-27", "windows-2028")),
            encoding="utf-8",
        )
        result = self.run_updater()
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        lists = self.assert_valid_matrix()
        self.assertEqual(lists["linux"], ["ubuntu-24.04", "ubuntu-26.04", "ubuntu-28.04"])
        self.assertEqual(lists["macos"], ["macos-15", "macos-26", "macos-27"])
        self.assertEqual(lists["windows"], ["windows-2022", "windows-2028"])
        self.assertEqual(lists["pcre1"], ["ubuntu-24.04"])
        self.assertEqual(len(self.changes.read_text(encoding="utf-8").splitlines()), 3)

    def test_beta_and_preview_images_are_not_added(self):
        new_labels = ("ubuntu-28.04", "macos-27", "windows-2028")
        for status in ("beta", "preview"):
            with self.subTest(status=status):
                self.readme.write_text(
                    catalog(extra=new_labels, statuses=dict.fromkeys(new_labels, status)),
                    encoding="utf-8",
                )
                result = self.run_updater()
                self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
                self.assert_no_changes()
                self.assert_valid_matrix()

    def test_announced_image_is_dropped_before_retirement(self):
        self.announcements.write_text(
            announcement(
                "[macOS] The macOS 15 Sequoia based runner images will begin "
                "deprecation on August 2 and will be fully unsupported by November 29, 2027"
            ),
            encoding="utf-8",
        )
        result = self.run_updater()
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(self.assert_valid_matrix()["macos"], ["macos-26"])
        self.assertEqual(
            self.changes.read_text(encoding="utf-8"),
            "- drop macos-15 (deprecation announced): " + ANNOUNCEMENT_URL + "\n",
        )

    def test_tool_deprecation_does_not_remove_an_image(self):
        self.announcements.write_text(
            announcement("Deprecation of Clang 14 on Ubuntu 24.04 based runner images"),
            encoding="utf-8",
        )
        result = self.run_updater()
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assert_no_changes()
        self.assert_valid_matrix()

    def test_deprecated_badge_drops_image_and_preserves_announcement_link(self):
        self.readme.write_text(
            catalog(statuses={"macos-15": "deprecated"}), encoding="utf-8"
        )
        result = self.run_updater()
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(self.assert_valid_matrix()["macos"], ["macos-26"])
        self.assertEqual(
            self.changes.read_text(encoding="utf-8"),
            "- drop macos-15 (deprecated): " + ANNOUNCEMENT_URL + "\n",
        )

    def test_every_badge_form_of_the_readme_is_read(self):
        # Each form is on an image of its own: the retired images are listed
        # here, the unfinished ones are newer than every listed one.
        shield = "https://img.shields.io/badge/-{0}-red"
        forms = (
            "[{0}](" + ANNOUNCEMENT_URL + ")", "<sup>{0}</sup>", "[{0}]", "`{0}`",
            "![{0}](" + shield + ")", "[![{0}](" + shield + ")](" + ANNOUNCEMENT_URL + ")",
        )
        retired = ["deprecated", "Deprecated"]
        unfinished = ["beta", "Beta", "preview"]
        old = {
            "ubuntu-{}.04".format(number): badge for number, badge in enumerate(
                (form.format(word) for form in forms for word in retired), 10)
        }
        new = {
            "ubuntu-{}.04".format(number): badge for number, badge in enumerate(
                (form.format(word) for form in forms for word in unfinished), 30)
        }
        badges = {**old, **new}
        for badge_column in (False, True):
            with self.subTest(badge_column=badge_column):
                self.write_matrix(linux=list(old) + DEFAULT_LISTS["linux"])
                self.readme.write_text(
                    catalog(extra=badges, badges=badges, badge_column=badge_column),
                    encoding="utf-8",
                )
                result = self.run_updater()
                self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
                linux = self.assert_valid_matrix()["linux"]
                self.assertEqual(
                    {label: badges.get(label) for label in linux},
                    dict.fromkeys(DEFAULT_LISTS["linux"]),
                )
                self.assertEqual(
                    self.changes.read_text(encoding="utf-8").splitlines(),
                    ["- drop {} (deprecated): {}".format(
                        label, ANNOUNCEMENT_URL if ANNOUNCEMENT_URL in badge else README_URL.format(label))
                     for label, badge in old.items()],
                )

    def test_target_of_a_link_is_no_status(self):
        self.readme.write_text(
            catalog(badges={"macos-15": "[notes](https://example.invalid/deprecated/beta)"}),
            encoding="utf-8",
        )
        result = self.run_updater()
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assert_no_changes()

    def test_only_labels_that_will_be_deprecated_are_announced(self):
        # windows-2025, which the text suggests instead, must stay
        listed = ["windows-2022", "windows-2025", VS2026]
        self.readme.write_text(
            catalog(aliases={"windows-2025": VS2026}), encoding="utf-8"
        )
        self.announcements.write_text(
            announcement(VS2026_TITLE, VS2026_BODY), encoding="utf-8"
        )
        self.write_matrix(windows=listed)
        result = self.run_updater()
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(self.assert_valid_matrix()["windows"], listed[:2])
        self.assertEqual(
            self.changes.read_text(encoding="utf-8"),
            "- drop {} (deprecation announced): {}\n".format(VS2026, ANNOUNCEMENT_URL),
        )

    def test_labels_in_the_text_of_an_announcement(self):
        for title, body, dropped in (
            ("Ubuntu changes", "GitHub Actions announcing the deprecation process for "
             "`ubuntu-24.04` and `ubuntu-24.04-arm`. Use `ubuntu-26.04`.", True),
            ("The `ubuntu-22.04` and `ubuntu-24.04` labels will be retired", "", True),
            ("Clang 14", "Clang 14 on `ubuntu-24.04` will be deprecated.", False),
            ("Clang 14", "`ubuntu-24.04` will begin the deprecation of Clang 14.", False),
            ("New images", "`ubuntu-24.04` is still available.", False),
        ):
            with self.subTest(title=title, body=body):
                self.write_matrix(pcre1=["ubuntu-26.04"])
                self.announcements.write_text(announcement(title, body), encoding="utf-8")
                result = self.run_updater()
                self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
                self.assertEqual("ubuntu-24.04" not in self.result_lists()["linux"], dropped)

    def test_windows_announcement_covers_the_visual_studio_label_of_the_image(self):
        self.announcements.write_text(
            announcement("The Windows Server 2025 runner image will begin deprecation soon"),
            encoding="utf-8",
        )
        for name, table, windows in (
            ("same image", catalog(aliases={"windows-2025": VS2026}), ["windows-2022"]),
            ("image of its own", catalog(extra=(VS2026,)), ["windows-2022", VS2026]),
        ):
            with self.subTest(name):
                self.write_matrix(windows=["windows-2022", VS2026])
                self.readme.write_text(table, encoding="utf-8")
                result = self.run_updater()
                self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
                self.assertEqual(self.result_lists()["windows"], windows)

    def test_visual_studio_labels_are_not_added(self):
        self.write_matrix(windows=[VS2026, "windows-2022"], ignore=[])
        self.readme.write_text(
            catalog(extra=("windows-2028",),
                    aliases={"windows-2025": VS2026, "windows-2028": "windows-2028-vs2029"}),
            encoding="utf-8",
        )
        result = self.run_updater()
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(self.result_lists()["windows"], [VS2026, "windows-2022", "windows-2028"])

    def test_new_image_replaces_the_last_listed_ones(self):
        self.readme.write_text(
            catalog(extra=("macos-27", "windows-2028"),
                    removed=("macos-15", "macos-26", "windows-2022")),
            encoding="utf-8",
        )
        result = self.run_updater()
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        lists = self.assert_valid_matrix()
        self.assertEqual(lists["macos"], ["macos-27"])
        self.assertEqual(lists["windows"], ["windows-2028"])
        self.assertEqual(
            [line.split(":")[0] for line in self.changes.read_text(encoding="utf-8").splitlines()],
            ["- add macos-27", "- drop macos-15 (removed)", "- drop macos-26 (removed)",
             "- add windows-2028", "- drop windows-2022 (removed)"],
        )

    def test_every_way_to_write_a_name_is_read(self):
        self.readme.write_text(catalog(removed=("macos-15",)), encoding="utf-8")
        for name in ("macos-15", '"macos-15"', "'macos-15'", "macos-15  # old", "'macos-15' # old"):
            with self.subTest(name=name):
                self.write_matrix(macos=[name, "macos-26"])
                self.matrix.write_text(
                    self.original.replace("macos:\n", "macos:  # images\n"), encoding="utf-8"
                )
                result = self.run_updater()
                self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
                self.assertEqual(self.assert_valid_matrix()["macos"], ["macos-26"])

    def test_other_ways_to_write_a_list_are_reported(self):
        for old, new in (
            ("macos:\n  - macos-15\n  - macos-26\n", "macos: [macos-15, macos-26]\n"),
            ("macos:\n  - macos-15\n", "macos:\n  -\n    macos-15\n"),
            # read by line, the list would end after its first entry
            ("  - macos-15\n  - macos-26\n", "  - macos-15\n  -\n    macos-26\n"),
            ("ignore:\n  - windows-2025\n", "ignore: [windows-2025]\n"),
        ):
            with self.subTest(new=new):
                self.write_matrix()
                self.assertIn(old, self.original)
                self.original = self.original.replace(old, new)
                self.matrix.write_text(self.original, encoding="utf-8")
                result = self.run_updater()
                self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
                self.assertIn("write it as one", result.stdout)
                self.assert_no_changes()
                self.assertEqual(self.calls.read_text(encoding="utf-8"), "")

    def test_removed_image_is_dropped(self):
        self.readme.write_text(catalog(removed=("macos-15",)), encoding="utf-8")
        result = self.run_updater()
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(self.assert_valid_matrix()["macos"], ["macos-26"])
        self.assertIn(
            "- drop macos-15 (removed):",
            self.changes.read_text(encoding="utf-8"),
        )

    def test_last_runner_failure_preserves_successful_updates_to_other_lists(self):
        self.readme.write_text(
            catalog(removed=("windows-2022", "macos-15")), encoding="utf-8"
        )
        result = self.run_updater()
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        lists = self.assert_valid_matrix()
        self.assertEqual(lists["windows"], ["windows-2022"])
        self.assertEqual(lists["macos"], ["macos-26"])
        changes = self.changes.read_text(encoding="utf-8")
        self.assertIn("- drop macos-15 (removed):", changes)
        self.assertNotIn("windows-2022", changes)

    def test_last_pcre1_runner_rolls_back_linux_but_keeps_other_updates(self):
        self.readme.write_text(
            catalog(removed=("ubuntu-24.04", "macos-15")), encoding="utf-8"
        )
        result = self.run_updater()
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        lists = self.assert_valid_matrix()
        self.assertEqual(lists["linux"], DEFAULT_LISTS["linux"])
        self.assertEqual(lists["pcre1"], DEFAULT_LISTS["pcre1"])
        self.assertEqual(lists["macos"], ["macos-26"])
        self.assertNotIn("ubuntu-24.04", self.changes.read_text(encoding="utf-8"))
        self.assertIn("last runner", result.stdout)

    def test_linux_drop_removes_matching_pcre1_entry(self):
        self.write_matrix(
            linux=["ubuntu-22.04", "ubuntu-24.04", "ubuntu-26.04"],
            pcre1=["ubuntu-22.04", "ubuntu-24.04"],
            pinned=[],
        )
        self.write_workflow("runs-on: ubuntu-latest")
        self.announcements.write_text(
            announcement("[Ubuntu] The Ubuntu 22 based runner images will begin deprecation"),
            encoding="utf-8",
        )
        result = self.run_updater()
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        lists = self.assert_valid_matrix()
        self.assertEqual(lists["linux"], DEFAULT_LISTS["linux"])
        self.assertEqual(lists["pcre1"], ["ubuntu-24.04"])
        self.assertEqual(len(self.changes.read_text(encoding="utf-8").splitlines()), 1)

    def test_duplicate_required_lists_fail_before_any_api_call(self):
        for key in ("linux", "pcre1", "macos", "windows"):
            with self.subTest(key=key):
                self.write_matrix(**{key: DEFAULT_LISTS[key] + [DEFAULT_LISTS[key][0]]})
                result = self.run_updater()
                self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
                self.assertIn("duplicate runner labels", result.stdout)
                self.assert_no_changes()
                self.assertEqual(self.calls.read_text(encoding="utf-8"), "")

    def test_duplicate_pcre1_cannot_leave_a_retired_runner_outside_linux(self):
        self.write_matrix(pcre1=["ubuntu-24.04", "ubuntu-24.04"])
        self.announcements.write_text(
            announcement("[Ubuntu] The Ubuntu 24 based runner images will begin deprecation"),
            encoding="utf-8",
        )
        result = self.run_updater()
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assertIn("pcre1", result.stdout)
        self.assertIn("duplicate runner labels", result.stdout)
        self.assert_no_changes()
        self.assertEqual(self.calls.read_text(encoding="utf-8"), "")

    def test_quoted_and_unquoted_duplicate_labels_are_the_same_runner(self):
        self.write_matrix(pcre1=["ubuntu-24.04", '"ubuntu-24.04"'])
        result = self.run_updater()
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assertIn("duplicate runner labels", result.stdout)
        self.assert_no_changes()

    def test_empty_unknown_and_missing_linux_lists_are_rejected(self):
        for key, values, message in (
            ("linux", None, 'no single non-empty "linux:" list'),
            ("linux", [], 'no single non-empty "linux:" list'),
            ("pcre1", [], 'no single non-empty "pcre1:" list'),
            ("macos", [], 'no single non-empty "macos:" list'),
            ("windows", [], 'no single non-empty "windows:" list'),
            ("macosx", ["macos-26"], "does not know: macosx"),
        ):
            with self.subTest(key=key, values=values):
                self.write_matrix(**{key: values})
                result = self.run_updater()
                self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
                self.assertIn(message, result.stdout)
                self.assert_no_changes()
                self.assertEqual(self.calls.read_text(encoding="utf-8"), "")

    def test_lists_that_the_branch_does_not_have_are_skipped(self):
        self.readme.write_text(
            catalog(extra=("ubuntu-28.04", "macos-27", "windows-2028"), removed=("ubuntu-24.04",)),
            encoding="utf-8",
        )
        self.write_matrix(pcre1=None, macos=None, windows=None, ignore=None, pinned=None)
        self.write_workflow("runs-on: ubuntu-latest")
        result = self.run_updater()
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(self.result_lists(), {"linux": ["ubuntu-26.04", "ubuntu-28.04"]})
        self.assertEqual(len(self.changes.read_text(encoding="utf-8").splitlines()), 2)

    def test_checkout_of_another_branch_is_updated(self):
        # as on v2/master: one list, and jobs with a runner of their own
        branch = self.root / "base"
        shutil.copytree(self.root / ".github" / "workflows", branch / ".github" / "workflows")
        matrix = branch / ".github" / "runner-matrix.yml"
        text = (
            "linux:\n  - ubuntu-24.04\n\ncppcheck: ubuntu-24.04\nwindows_ci: windows-latest\n"
            "windows_release: windows-2022\n\nignore:\n  - ubuntu-26.04\npinned:\n  - ubuntu-22.04\n"
        )
        self.readme.write_text(catalog(extra=("ubuntu-28.04", "macos-27")), encoding="utf-8")
        retired = announcement("The Windows 2022 Actions runner image will begin deprecation soon")
        report = '"windows_release:" of .github/runner-matrix.yml is windows-2022, which is to be deprecated'
        for pinned, announcements, code in (
            ("ubuntu-22.04", "[]", 0), ("ubuntu-22.04", retired, 1), ("windows-2022", retired, 0),
        ):
            with self.subTest(pinned=pinned, code=code):
                before = text.replace("ubuntu-22.04", pinned)
                matrix.write_text(before, encoding="utf-8")
                self.announcements.write_text(announcements, encoding="utf-8")
                self.write_workflow("runs-on: windows-2019")  # not the workflows of this checkout
                result = self.run_updater("base")
                self.assertEqual(result.returncode, code, result.stdout + result.stderr)
                self.assertEqual("::error file=.github/runner-matrix.yml::" + report in result.stdout, code == 1)
                self.assertEqual(
                    "::warning file=.github/runner-matrix.yml::" + report in result.stdout, pinned == "windows-2022"
                )
                self.assertNotIn("windows-2019", result.stdout)
                self.assertEqual(
                    matrix.read_text(encoding="utf-8"),
                    before.replace("linux:\n  - ubuntu-24.04\n", "linux:\n  - ubuntu-24.04\n  - ubuntu-28.04\n"),
                )
                self.assertEqual(
                    self.changes.read_text(encoding="utf-8"),
                    "- add ubuntu-28.04: " + README_URL.format("ubuntu-28.04") + "\n",
                )
                self.assertEqual(self.matrix.read_text(encoding="utf-8"), self.original)

    def test_pinned_image_stays_in_its_list(self):
        self.write_matrix(linux=["ubuntu-22.04", *DEFAULT_LISTS["linux"]], pcre1=["ubuntu-22.04", "ubuntu-24.04"])
        self.readme.write_text(catalog(removed=("ubuntu-24.04",)), encoding="utf-8")
        self.announcements.write_text(
            announcement("[Ubuntu] The Ubuntu 22 based runner images will begin deprecation"),
            encoding="utf-8",
        )
        result = self.run_updater()
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        lists = self.assert_valid_matrix()
        self.assertEqual(lists["linux"], ["ubuntu-22.04", "ubuntu-26.04"])
        self.assertEqual(lists["pcre1"], ["ubuntu-22.04"])
        self.assertIn("the linux: list of .github/runner-matrix.yml holds ubuntu-22.04", result.stdout)
        self.assertNotIn("22.04", self.changes.read_text(encoding="utf-8"))

    def test_initial_pcre1_must_be_a_subset_of_linux(self):
        self.write_matrix(pcre1=["ubuntu-22.04"])
        result = self.run_updater()
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assertIn("names an image that linux does not", result.stdout)
        self.assert_no_changes()
        self.assertEqual(self.calls.read_text(encoding="utf-8"), "")

    def test_api_failure_leaves_the_manifest_unchanged(self):
        self.readme.write_text(catalog(removed=("macos-15",)), encoding="utf-8")
        for endpoint in ("readme", "announcements"):
            with self.subTest(endpoint=endpoint):
                result = self.run_updater(api_failure=endpoint)
                self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
                self.assert_no_changes()
                self.assert_valid_matrix()

    def test_unparseable_catalog_leaves_the_manifest_unchanged(self):
        self.readme.write_text("# Unavailable runner catalog\n", encoding="utf-8")
        result = self.run_updater()
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assert_no_changes()
        self.assert_valid_matrix()

    def test_runners_of_the_workflow_jobs_are_read_without_comments(self):
        matrix = "runs-on: x\n    strategy:\n      matrix:\n        "
        for runner, reported in (
            ("runs-on: windows-2019", True),
            ("runs-on: [self-hosted, 'windows-2019']", True),
            ("runs-on: ${{ inputs.old && 'windows-2019' || 'windows-2022' }}", True),
            (matrix + "os:\n          - windows-2019", True),
            (matrix + "include:\n          - os: windows-2019", True),
            ("runs-on: windows-2022  # replacing windows-2019", False),
            ("runs-on: windows-2022\n    # os: windows-2019", False),
            ("runs-on: windows-2022\n    name: not on windows-2019", False),
        ):
            with self.subTest(runner=runner):
                self.write_workflow(runner)
                result = self.run_updater()
                self.assertEqual(result.returncode, int(reported), result.stdout + result.stderr)
                self.assertEqual("runs on windows-2019, which is no longer hosted" in result.stdout, reported)
                self.assert_no_changes()

    def test_unpinned_fixed_retired_runner_is_reported_as_an_error(self):
        self.write_matrix(pinned=[])
        self.announcements.write_text(
            announcement("[Ubuntu] The Ubuntu 22 based runner images will begin deprecation"),
            encoding="utf-8",
        )
        result = self.run_updater()
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assertIn("change it by hand", result.stdout)
        self.assert_no_changes()
        self.assert_valid_matrix()


if __name__ == "__main__":
    unittest.main()

