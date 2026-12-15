#!/usr/bin/env bash
set -euo pipefail

readonly repository=owasp-modsecurity/ModSecurity
readonly base=v2/master
readonly branch=bot/update-runners/v2/master
readonly bot_email=41898282+github-actions[bot]@users.noreply.github.com
readonly trailer='Runner-Update-Bot: v2'
readonly file=.github/runner-matrix.yml
readonly title='ci(v2): update Ubuntu runner matrix'

if [[ ${GITHUB_REPOSITORY:-} != "$repository" ]]; then
  echo '::error::v2 runner update proposals may only be published in the upstream repository.'
  exit 1
fi

plan=${1:?Pass the runner update plan path}
if ! jq -e '.changes | length > 0' "$plan" > /dev/null; then
  echo 'No eligible runner updates to publish.'
  exit 0
fi

desired=$(jq -ce '.linux' "$plan")
before=$(yq -o=json -I=0 '.' "$file")
RUNNER_UPDATE_LINUX_JSON="$desired" yq -i '.linux = env(RUNNER_UPDATE_LINUX_JSON)' "$file"
after=$(yq -o=json -I=0 '.' "$file")
if ! jq -e --argjson original "$before" --argjson desired "$desired" \
  '. == ($original | .linux = $desired)' <<< "$after" > /dev/null \
  || [[ $(git status --porcelain --untracked-files=no) != " M $file" ]]; then
  echo '::error::Unexpected changes while applying the v2 runner proposal.'
  exit 1
fi

base_sha=$(git rev-parse HEAD)
current_base=$(git ls-remote --heads origin "refs/heads/${base}" | cut -f1)
if [[ "$base_sha" != "$current_base" ]]; then
  echo '::error::v2/master changed while computing the update. Run the updater again on the current base.'
  exit 1
fi

api="repos/${repository}/pulls"
owner="${repository%%/*}"
proposals=$(gh api --method GET --paginate --slurp "$api" \
  -f state=all -f base="$base" -f head="${owner}:${branch}" -f per_page=100)
proposal_hash=$(printf '%s' "$desired" | sha256sum | cut -d' ' -f1)
marker="<!-- modsecurity-v2-runner-update:${proposal_hash} -->"
if jq -e --arg marker "$marker" 'any(.[][]; .state == "closed" and .merged_at == null
  and .user.login == "github-actions[bot]" and ((.body // "") | contains($marker)))' \
  <<< "$proposals" > /dev/null; then
  echo 'This runner proposal was closed without merging. Leaving it closed.'
  exit 0
fi

open_pr=$(jq -c '[.[][] | select(.state == "open")]
  | if length <= 1 then .[0] else error("Multiple open runner update proposals") end' <<< "$proposals")
if [[ "$open_pr" != null ]] && ! jq -e --arg repo "$repository" --arg base "$base" --arg branch "$branch" '
  .user.login == "github-actions[bot]" and .head.repo.full_name == $repo and .base.repo.full_name == $repo
  and .head.ref == $branch and .base.ref == $base
  and ((.body // "") | contains("<!-- modsecurity-v2-runner-update:"))
' <<< "$open_pr" > /dev/null; then
  echo '::error::The open pull request does not belong to this runner updater.'
  exit 1
fi

remote_sha=$(git ls-remote --heads origin "refs/heads/${branch}" | cut -f1)
if [[ -n "$remote_sha" ]]; then
  git fetch --quiet --depth=2 origin "refs/heads/${branch}"
  if [[ $(git rev-parse FETCH_HEAD) != "$remote_sha"
        || $(git show -s --format=%ce FETCH_HEAD) != "$bot_email"
        || $(git diff-tree --no-commit-id --name-only -r FETCH_HEAD) != "$file" ]] \
      || ! git show -s --format=%B FETCH_HEAD | grep -Fx "$trailer" > /dev/null; then
    echo '::error::The existing branch head is not a runner matrix commit from this updater.'
    exit 1
  fi
fi
if [[ "$open_pr" != null && $(jq -r .head.sha <<< "$open_pr") != "$remote_sha" ]]; then
  echo '::error::The open pull request head changed while computing the update.'
  exit 1
fi

if [[ -n "$remote_sha" && $(git rev-parse FETCH_HEAD^) == "$base_sha" ]] \
    && git diff --quiet "$remote_sha" -- "$file"; then
  echo 'The proposal branch already has this update.'
  if [[ "$open_pr" != null ]] && jq -e --arg marker "$marker" '(.body // "") | contains($marker)' \
    <<< "$open_pr" > /dev/null; then
    exit 0
  fi
else
  git add -- "$file"
  git -c user.name='github-actions[bot]' -c user.email="$bot_email" \
    commit -m "$title" -m "$trailer"
  git push --force-with-lease="refs/heads/${branch}:${remote_sha}" origin "HEAD:refs/heads/${branch}"
fi

body="${RUNNER_TEMP}/v2-runner-pr.md"
{
  printf '%s\n\n' "$marker"
  printf '%s\n\n' 'Update the Ubuntu runner list in `.github/runner-matrix.yml`.'
  jq -r '.changes[]' "$plan"
  printf '\n[Runner update workflow](%s/%s/actions/runs/%s).\n' \
    "$GITHUB_SERVER_URL" "$repository" "$GITHUB_RUN_ID"
} > "$body"

if [[ "$open_pr" != null ]]; then
  number=$(jq -er .number <<< "$open_pr")
  gh api -X PATCH "${api}/${number}" -f title="$title" -F body=@"$body" --jq .html_url
else
  gh pr create --repo "$repository" --base "$base" --head "$branch" --title "$title" --body-file "$body"
fi
