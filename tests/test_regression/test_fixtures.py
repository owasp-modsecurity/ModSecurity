"""Runs every test case captured from tests/regression/*.t (via
dump_regression_fixtures.pl into tests/regression/fixtures/*.json) against a
live Apache + mod_security2. One pytest case per original Perl test entry,
so there's no hand-maintained Python file to fall out of sync with the .t
sources - re-run tests/regenerate_regression_fixtures.sh after editing a .t
file and these tests pick it up automatically.
"""

from pathlib import Path

import pytest

from ..apache_server import have_yajl
from ..regression_fixtures import discover_fixtures

FIXTURES = discover_fixtures()
HAVE_YAJL = have_yajl(Path(__file__).resolve().parent.parent)

# These check the exact byte content ModSecurity's FULL_REQUEST/
# FULL_REQUEST_LENGTH variables reconstruct from the *client's* request
# headers - which depends on the exact header set/order a given HTTP client
# sends (LWP::UserAgent's own TE/Connection/Accept-Encoding defaults and
# header ordering, specifically), not on anything ModSecurity itself does.
# `requests`/urllib3 has a different header fingerprint (and urllib3 injects
# its own Accept-Encoding beneath the `requests` session-header layer, so it
# can't be fully overridden from here) - this is a client-library
# difference, not a migration bug. Skipped rather than chasing byte-for-byte
# LWP parity via a different HTTP stack.
# Keyed by comment rather than index, so adding a test to the .t file does
# not silently move the skip onto a different case.
_KNOWN_CLIENT_FINGERPRINT_DIVERGENCE = {
    ("target/00-targets.t", "FULL_REQUEST (get)"),
    ("target/00-targets.t", "FULL_REQUEST (post)"),
    ("target/00-targets.t", "FULL_REQUEST_LENGTH (get)"),
    ("target/00-targets.t", "FULL_REQUEST_LENGTH (post)"),
}


def _test_id(entry):
    return f"{entry['_source']}#{entry['_index']}:{entry.get('comment', '?')}"


def _fixture_key(entry):
    return (entry['_source'], entry.get('comment'))


@pytest.mark.regression
@pytest.mark.apache
@pytest.mark.parametrize("entry", FIXTURES, ids=[_test_id(e) for e in FIXTURES])
def test_regression_fixture(modsec_test, entry):
    if _fixture_key(entry) in _KNOWN_CLIENT_FINGERPRINT_DIVERGENCE:
        pytest.skip("depends on the HTTP client's exact header fingerprint (LWP vs requests) - see comment above")
    # The .t file's own "skip" key, as run-regression-tests.pl honors it.
    if entry.get("skip"):
        pytest.skip(entry["skip"])
    if entry.get("skip_without_yajl") and not HAVE_YAJL:
        pytest.skip(entry["skip_without_yajl"])

    result = modsec_test.run_regression_test(entry)
    if result.skipped:
        pytest.skip(result.message)
    assert result.success, f"{_test_id(entry)} failed: {result.message}"
