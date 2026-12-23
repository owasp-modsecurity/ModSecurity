#!/usr/bin/env bash
# Publish the changes recorded by update-runners.sh. A successful check with
# no changes also withdraws an obsolete bot proposal. A failed check without
# changes leaves existing proposals alone; valid partial changes may still
# be published. Runs in the checkout of $BASE. Needs git, gh, jq and the
# workflow environment.
# Usage: update-runners-pr.sh <changes file> <success|failure>
set -Eeuo pipefail

if [[ "$#" -ne 2 || ( "$2" != success && "$2" != failure ) ]]; then
  echo "usage: $0 <changes file> <success|failure>" >&2
  exit 1
fi
list="$1"
outcome="$2"
withdrawn_marker='<!-- modsecurity-runner-update:withdrawn -->'

# The calls below that can fail on their own (GitHub API, push)
# report it; any other failing command stops the step, named here.
trap 'echo "::error::Line ${LINENO}: \"${BASH_COMMAND}\" failed (exit status $?)"' ERR

# Prints the pull requests of state $1 (open or closed) from $BRANCH of this
# repository into $BASE, as a JSON array. Anyone can open a pull request from
# a branch of the same name in a fork, and "gh pr list --head" finds that one
# too: ask for the owner of the branch, and keep only this repository (an
# owner can have a fork of it under another name).
pull_requests() {
  local state="$1"
  gh api --method GET --paginate "repos/${GITHUB_REPOSITORY}/pulls" --jq '.[]' \
      -f head="${GITHUB_REPOSITORY%%/*}:${BRANCH}" -f base="$BASE" -f state="$state" \
      -f per_page=100 \
    | jq -cs --arg repo "$GITHUB_REPOSITORY" 'map(select(.head.repo.full_name == $repo))'
}

# Whether the pull request $1 (JSON of the REST API) is an open one of this
# workflow. The REST API names the author github-actions[bot]; gh's GraphQL
# author can instead be named app/github-actions.
is_bot_proposal() {
  local json="$1"
  jq -e --arg repo "$GITHUB_REPOSITORY" --arg head "$BRANCH" --arg base "$BASE" '
      .state == "open" and .user.login == "github-actions[bot]" and
      .head.ref == $head and .base.ref == $base and
      .head.repo.full_name == $repo and .base.repo.full_name == $repo
    ' <<< "$json" > /dev/null
}

file=.github/runner-matrix.yml
if git diff --quiet; then
  if [[ "$outcome" != success ]]; then
    echo "No changes to publish; the failed update leaves existing pull requests alone"
    exit 0
  fi
  if ! open=$(pull_requests open); then
    echo "::error::Could not look up the open pull request for ${BRANCH}."
    exit 1
  fi
  pr=$(jq -r '.[0].number // empty' <<< "$open")
  if [[ -z "$pr" ]]; then
    echo "Nothing to update"
    exit 0
  fi
  # Recheck the author, both refs and repositories before closing.
  if ! current=$(gh api "repos/${GITHUB_REPOSITORY}/pulls/${pr}"); then
    echo "::error::Could not read pull request #${pr}: not withdrawing it."
    exit 1
  fi
  if ! is_bot_proposal "$current"; then
    echo "::notice::Pull request #${pr} is not an open runner update from github-actions[bot] for this repository and base: leaving it alone"
    exit 0
  fi
  body="${RUNNER_TEMP}/withdrawn-body.md"
  jq -r '.body // ""' <<< "$current" > "$body"
  if ! grep -Fxq "$withdrawn_marker" "$body"; then
    printf '\n%s\n\nWithdrawn automatically: the runner update no longer differs from %s.\n' \
      "$withdrawn_marker" "$BASE" >> "$body"
  fi
  # State and marker belong in the same API update, so an automatically
  # withdrawn proposal cannot be mistaken for a maintainer's rejection.
  if ! gh api -X PATCH "repos/${GITHUB_REPOSITORY}/pulls/${pr}" \
       -f state=closed -F body=@"$body" --jq .html_url; then
    echo "::error::Could not withdraw obsolete pull request #${pr}."
    exit 1
  fi
  echo "Withdrew obsolete runner update #${pr}"
  exit 0
fi
git diff
if [[ ! -f "$list" ]]; then
  echo "::error::The update script wrote no change list: not committing."
  exit 1
fi

# the lines of the input, joined with ", "
join() { awk '{ printf "%s%s", (NR > 1 ? ", " : ""), $0 }'; }
# the images, without their quotes, that the lines of $diff with the sign $1
# (+ or -) name
changed() {
  local sign="$1"
  sed -nE "s/^[${sign}] *- [\"']?([^ #\"']+).*\$/\1/p" <<< "$diff" | sort -u | join
}

# The title and description come from the change list, which the
# script writes after the file. The images that the changed lines
# add and drop must be those that the list names, and every changed
# line must be a "- image" line of the file.
labels='ubuntu-[0-9]+\.04|macos-[0-9]+|windows-[0-9]{4}'
form="^- (add (${labels})|drop (${labels})(-vs[0-9]+)? \((deprecated|deprecation announced|removed)\)): https://github\.com/[^ ]+$"
diff=$(git diff -U0 -- "$file")
found="add $(changed +); drop $(changed -)"
listed="add $(sed -n 's/^- add \([^:]*\): .*$/\1/p' "$list" | sort -u | join); drop $(sed -n 's/^- drop \([^ ]*\) .*$/\1/p' "$list" | sort -u | join)"
odd=$(grep -E '^[-+]' <<< "$diff" | grep -vE '^(\+\+\+|---) ' | grep -cvE "^[-+] *- ([a-z0-9.-]+|\"[a-z0-9.-]+\"|'[a-z0-9.-]+')( +#.*)?\$") || true
malformed=$(grep -cvE "$form" "$list") || true
lines=$(grep -c '' "$list") || true
others=$(git diff --name-only | grep -cvxF "$file") || true
if [[ "$malformed" != 0 ]] || [[ "${lines:-0}" -eq 0 ]] || [[ "$found" != "$listed" ]] \
   || [[ "$odd" != 0 ]] || [[ "$others" != 0 ]]; then
  echo "::error::The change list (${lines:-no} lines, ${malformed:-?} malformed; ${listed}) does not match the changes (${found}; ${odd:-?} other lines, ${others:-?} other files): not committing."
  exit 1
fi
# e.g. "ci: update the runners: add macos-27, drop macos-15", and "ci(v2): ..."
# on v2/master, as the same image can be new on both branches
scope=""
if [[ "$BASE" == v2/* ]]; then
  scope="(v2)"
fi
title="ci${scope}: update the runners: $(sed -E 's/^- (add|drop) ([^ :]+).*$/\1 \2/' "$list" | join)"

if ! closed=$(pull_requests closed); then
  echo "::error::Could not look up the closed pull requests for ${BRANCH}."
  exit 1
fi
if jq -e --arg title "$title" --arg marker "$withdrawn_marker" '
    any(.[]; .title == $title and .merged_at == null and
      ((.body // "") | contains($marker) | not))
  ' <<< "$closed" > /dev/null; then
  echo "::notice::A pull request for these changes was closed without merging: not opening it again"
  exit 0
fi
# A marker can survive a maintainer reopening and then rejecting the PR.
# Check only matching marked proposals, across all event pages. The API
# documents created_at, but does not promise event order. Ambiguous or
# unknown latest actors are treated as a rejection, including timestamp ties.
marked=$(jq -r --arg title "$title" --arg marker "$withdrawn_marker" '
    .[] | select(.title == $title and .merged_at == null and
      ((.body // "") | contains($marker))) | .number
  ' <<< "$closed")
while read -r previous; do
  [[ -n "$previous" ]] || continue
  if ! events=$(gh api --paginate --slurp "repos/${GITHUB_REPOSITORY}/issues/${previous}/events?per_page=100"); then
    echo "::error::Could not read the close events of pull request #${previous}: not publishing."
    exit 1
  fi
  automatic=$(jq -r '
      [.[][] | select(.event == "closed")] |
      if length == 0 or any(.[]; (.created_at | type) != "string") then false
      else (map(.created_at) | max) as $latest |
        all(.[] | select(.created_at == $latest); .actor.login == "github-actions[bot]")
      end
    ' <<< "$events")
  if [[ "$automatic" != true ]]; then
    echo "::notice::Pull request #${previous} was not last closed automatically: not opening these changes again"
    exit 0
  fi
done <<< "$marked"

body="${RUNNER_TEMP}/body.md"
# "|| ...", not "if ! { ... } > file": bash does not negate the
# status of a group whose redirection fails
{
  echo "Changes to \`${file}\`, the runners of the build jobs on \`${BASE}\`:"
  echo
  cat "$list"
  echo
  echo "An image is added once the [Available Images](https://github.com/actions/runner-images#available-images) table of actions/runner-images lists it without a beta or preview badge, unless the \`ignore\` list names it; images older than the newest one listed are not added. An image is dropped once it is deprecated, an [announcement](https://github.com/actions/runner-images/issues?q=label%3AAnnouncement) says it will be, or the table no longer lists it, unless the \`pinned\` list names it; a \`pcre1\` list loses the images that \`linux\` drops. The jobs that name their image themselves keep it; the workflow reports those on a deprecated image for a change by hand."
  echo
  echo "Opened by the [Update runners](${GITHUB_SERVER_URL}/${GITHUB_REPOSITORY}/actions/runs/${GITHUB_RUN_ID}) workflow. GitHub holds the checks of a pull request opened by GitHub Actions (Quality Assurance, which builds on the new runners) until a maintainer selects **Approve workflows to run**. The workflow rewrites \`${BRANCH}\` when it finds more changes."
} > "$body" || {
  echo "::error::Could not write the pull request description to ${body}."
  exit 1
}

if ! open=$(pull_requests open); then
  echo "::error::Could not look up the open pull request for ${BRANCH}."
  exit 1
fi
pr=$(jq -r '.[0].number // empty' <<< "$open")
if [[ -n "$pr" ]]; then
  if ! current=$(gh api "repos/${GITHUB_REPOSITORY}/pulls/${pr}"); then
    echo "::error::Could not read pull request #${pr}: not updating it."
    exit 1
  fi
  if ! is_bot_proposal "$current"; then
    echo "::error::Pull request #${pr} from ${BRANCH} is not from github-actions[bot]: refusing to overwrite it"
    exit 1
  fi
fi

git config user.name "github-actions[bot]"
git config user.email "41898282+github-actions[bot]@users.noreply.github.com"
if ! git switch -c "$BRANCH" \
   || ! git commit -q -a -m "$title" -m "$(cat "$list")"; then
  echo "::error::Could not commit the update to ${BRANCH}."
  exit 1
fi

# leave the branch, and its approved checks, alone when it already
# holds this update on top of the current base; a branch on an older
# base can conflict with it even with the same file, so rebuild it
if git fetch -q --depth=2 origin "refs/heads/${BRANCH}" 2> /dev/null \
   && git diff --quiet FETCH_HEAD HEAD \
   && [[ "$(git rev-parse -q --verify 'FETCH_HEAD^')" = "$(git rev-parse HEAD^)" ]]; then
  echo "${BRANCH} already holds this update"
elif ! git push -f origin "HEAD:refs/heads/${BRANCH}"; then
  echo "::error::Could not push ${BRANCH}: no pull request opened or updated."
  exit 1
fi

if [[ -n "$pr" ]]; then
  if ! gh api -X PATCH "repos/${GITHUB_REPOSITORY}/pulls/${pr}" -f title="$title" -F body=@"$body" --jq .html_url; then
    echo "::error::Could not update the title and description of pull request #${pr}."
    exit 1
  fi
elif ! gh pr create --base "$BASE" --head "$BRANCH" --title "$title" --body-file "$body"; then
  echo "::error::Could not open the pull request for ${BRANCH}. Allow GitHub Actions to create pull requests in Settings > Actions > General."
  exit 1
fi
