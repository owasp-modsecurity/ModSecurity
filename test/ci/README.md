# Runner update regression tests

Run the runner automation tests from the repository root:

```sh
python3 -m unittest discover -s test/ci -p 'test_*.py' -v
```

The tests need Python 3, Bash, Git, jq, [yq](https://github.com/mikefarah/yq)
and the standard command-line tools used by the updater (including awk, grep,
sed and sort). They use Python's standard library, local temporary
repositories and a mocked GitHub CLI; they do not require a GitHub token or
contact GitHub. The Quality Assurance workflow runs them on pushes and pull
requests.

The updater tests exercise runner catalog and announcement fixtures,
addition and removal policies, invalid matrices, and failures that must
leave the matrix unchanged. Runner lists must be non-empty and contain
unique entries, and every PCRE1 runner must also be a Linux runner.
The updater checks these invariants before reading the catalog and again
before publishing a changed matrix, and that it reads the same names from
the lists as yq. The fixtures hold every form of status badge that the
README of actions/runner-images has used, and the text of an announcement
that names labels instead of an image. The script also updates the checkout
of another branch, as the workflow does for v2/master, whose file has only
some of the lists.

The pull request tests execute `.github/scripts/update-runners-pr.sh`
against a local Git remote. They cover publication, repeated runs,
rejected changes, obsolete proposals, and pull requests from branches of the
same name in forks, which must not affect the automation. A successful update
that no longer proposes changes withdraws an existing automation-created pull
request. A failed update must leave that pull request alone. Automatic
withdrawal is recorded separately from a maintainer's rejection, so the
same proposal can be made again if it later becomes valid. The most recent
close event must also belong to the automation: a later manual reopening
and rejection takes precedence over an old withdrawal marker.
