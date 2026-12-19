#!/usr/bin/env bash
# Keeps the runner lists of .github/runner-matrix.yml, the images that the
# build jobs run on, current with the GitHub-hosted runners, as
# actions/runner-images lists them (see "Runner images" below). Each branch has
# a file of its own with the lists that its workflows read: v3/master has all
# of these, v2/master only linux.
#  * linux (ubuntu-NN.04), macos (macos-NN) and windows (windows-NNNN): an
#    image is added once the "Available Images" table lists it without a beta
#    or preview badge, unless the ignore list names it. It is dropped once it
#    is deprecated, an announcement says it will be (GitHub fails jobs on it
#    in brownouts before it removes it), or the table no longer lists it.
#    Images older than the newest one listed are not added. A list stays as it
#    is when no image would be left, with the new ones counted.
#  * pcre1, the linux images that also build with PCRE1: loses the images
#    that the linux list drops, and gets no new one (Ubuntu 26.04 no longer
#    has the PCRE1 package). The linux list stays as it is rather than leave
#    pcre1 empty.
#  * The jobs that name their runner themselves (build-linux-old, the xcode
#    includes, runs-on), or read it from an entry of runner-matrix.yml that is
#    no list ("cppcheck: ubuntu-24.04"), keep it: one on a deprecated,
#    announced or removed image is reported for a change by hand.
#  * An image that the pinned list names is kept on purpose, in a list as well
#    as by a job: it is only warned about.
#
# Usage: update-runners.sh <changes file> [<checkout>]
# Updates the lists of the checkout, by default the one of this script. Writes
# one Markdown list item per change to the changes file
# ("- drop macos-15 (deprecation announced): <announcement URL>"), for the
# pull request that update-runners.yml opens; the file is empty when the lists
# are current. A list that fails a check stays as it was: the
# others are still updated, and the script exits 1 at the end.
# runner-matrix.yml is rewritten, and then the list written, only once all
# lists are done. The linux list is required. The lists of images must be
# non-empty and contain unique labels, and pcre1 must be a subset of linux,
# both before and after updates.
#
# Needs gh (GH_TOKEN in CI), yq and jq.
set -Eeuo pipefail
# Each list handles the failures it checks for (see below). Any other failing
# command stops the script, named in an error annotation.
trap 'echo "::error::update-runners.sh line ${LINENO}: \"${BASH_COMMAND}\" failed (exit status $?)"' ERR

if [[ "$#" -lt 1 || "$#" -gt 2 ]]; then
  echo "usage: $0 <changes file> [<checkout>]" >&2
  exit 1
fi

changes="$1"
: > "$changes"
root="$(cd "${2:-$(dirname "$0")/../..}" && pwd)"
matrix=.github/runner-matrix.yml
# the line before each list, after its indentation
pcre1_key="pcre1:"
ignore_key="ignore:"
pinned_key="pinned:"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
# The changes are made in copies of runner-matrix.yml: stage.$stage holds
# every change so far. Each list is edited in a new copy of it, $next, which
# becomes the stage only when the list is done without a failure, so that a
# failed list leaves no trace.
stage=0
copies=0
cp "$root/$matrix" "$work/stage.0"

# Prints "line number<TAB>indentation width<TAB>item<TAB>item as it is
# written<TAB>comment" for each item of the YAML list that follows the only
# line of file $1 that is $2 after its indentation (a comment may follow): its
# "- " lines, up to the first line that is no item, comment or blank line. The
# item is without quotes, the comment without "#". Fails when there is no such
# line, more than one, or no item.
list_items() {
  local file="$1" key="$2"
  KEY="$key" awk '
    BEGIN { key = ENVIRON["KEY"] }
    {
      line = $0
      sub(/^ +/, "", line)
      name = line
      sub(/ +(#.*)?$/, "", name)
    }
    in_list && line !~ /^(- |#|$)/ { in_list = 0 }
    in_list && line ~ /^- / {
      written = substr(line, 3)
      comment = ""
      if ((i = index(written, " #")) > 0) {
        comment = substr(written, i + 2)
        written = substr(written, 1, i - 1)
      }
      gsub(/^ +| +$/, "", written)
      gsub(/^ +| +$/, "", comment)
      item = written
      if (item ~ /^(".*"|\047.*\047)$/) item = substr(item, 2, length(item) - 2)
      print NR "\t" (length($0) - length(line)) "\t" item "\t" written "\t" comment
      items++
    }
    name == key { keys++; in_list = 1 }
    END { exit (keys == 1 && items > 0 ? 0 : 1) }' "$file"
}

# Check the relationships that the updater relies on before reading GitHub,
# and again before publishing the staged matrix. In particular, duplicates
# must not make the last PCRE1 runner look like more than one runner. The names
# that list_items reads must be those that yq reads, so that another way to
# write a list, such as "ignore: [windows-2025]", is reported and neither
# overlooked nor edited wrongly.
validate_matrix() {
  local file="$1" json key items names labels unknown linux="" pcre1=""
  if ! json=$(yq -o=json -I=0 '.' "$file"); then
    echo "::error::could not parse ${matrix}"
    return 1
  fi
  unknown=$(jq -r 'objects | to_entries[]
    | select((.value | type) == "array" and (.key | IN("linux", "pcre1", "macos", "windows", "ignore", "pinned") | not))
    | .key' <<< "$json")
  if [[ -n "$unknown" ]]; then
    echo "::error::${matrix} has a list that the update does not know: ${unknown//$'\n'/, }"
    return 1
  fi
  for key in linux pcre1 macos windows ignore pinned; do
    # a branch leaves out the lists that its workflows do not read
    if [[ "$key" != linux ]] && ! jq -e --arg key "$key" 'has($key)' <<< "$json" > /dev/null; then
      continue
    fi
    if ! names=$(jq -r --arg key "$key" '.[$key] // [] | .[]' <<< "$json"); then
      echo "::error::\"${key}:\" in ${matrix} is not a list"
      return 1
    fi
    if [[ -z "$names" ]]; then
      if [[ "$key" == ignore || "$key" == pinned ]]; then
        continue
      fi
      echo "::error::${matrix} has no single non-empty \"${key}:\" list"
      return 1
    fi
    if ! items=$(list_items "$file" "${key}:") || [[ "$(cut -f3 <<< "$items")" != "$names" ]]; then
      echo "::error::cannot read the ${key} list of ${matrix}: write it as one \"- name\" line per entry, below its key"
      return 1
    fi
    if ! awk -F'\t' '$3 == "" || seen[$3]++ { bad = 1 } END { exit bad }' <<< "$items"; then
      echo "::error::the ${key} list of ${matrix} contains empty or duplicate runner labels"
      return 1
    fi
    labels=$(cut -f3 <<< "$items") || return 1
    case "$key" in
      linux) linux="$labels" ;;
      pcre1) pcre1="$labels" ;;
      # The other lists need only the validation above.
      *) : ;;
    esac
  done
  if [[ -n "$pcre1" ]] && ! MATRIX_LINUX="$linux" awk '
    BEGIN {
      n = split(ENVIRON["MATRIX_LINUX"], labels, "\n")
      for (i = 1; i <= n; i++) allowed[labels[i]] = 1
    }
    !($0 in allowed) { bad = 1 }
    END { exit bad }' <<< "$pcre1"; then
    echo "::error::the pcre1 list of ${matrix} names an image that linux does not"
    return 1
  fi
}

# Edits line $2 of the copy $next: "replace" it, which must be $3, with $4;
# "delete" it, which must be $3; or "insert" $4 before it (the line after the
# last one appends $4).
edit_line() {
  local op="$1" n="$2" old="$3" new="$4" status=0
  OP="$op" N="$n" OLD="$old" NEW="$new" awk '
    BEGIN { op = ENVIRON["OP"]; n = ENVIRON["N"] + 0; old = ENVIRON["OLD"]; new = ENVIRON["NEW"] }
    NR == n {
      found = 1
      if (op == "insert") print new
      else if ($0 != old) bad = 1
      else if (op == "replace") { print new; next }
      else if (op == "delete") next
      else bad = 1
    }
    { print }
    END {
      if (op == "insert" && n == NR + 1) { print new; found = 1 }
      exit (found && !bad ? 0 : 3)
    }' "$next" > "$next.new" && mv "$next.new" "$next" || status=$?
  case "$status" in
    0) return 0 ;;
    3) echo "::error::cannot ${op} line ${n} of the copy of ${matrix}: it is not \"${old}\"" ;;
    *) echo "::error::could not rewrite the copy of ${matrix} (exit status ${status})" ;;
  esac
  return 1
}

# Prints line $1 of the copy $next.
line_of() {
  local n="$1"
  N="$n" awk 'NR == ENVIRON["N"] + 0 { print; exit }' "$next"
}

# Prints the list item $2 indented by $1 spaces, with comment $3 if not empty.
item_line() {
  local width="$1" item="$2" comment="$3"
  printf '%*s- %s%s\n' "$width" "" "$item" "${comment:+  # ${comment}}"
}

# Makes a new copy of the stage: $next.
new_copy() {
  copies=$((copies + 1))
  next="$work/stage.$copies"
  cp "$work/stage.$stage" "$next"
}

# Prints the newest of the versions on standard input.
newest() {
  sort -V | tail -n 1
}

# --- Runner images ---------------------------------------------------------
# The same code reads the images for .github/runner-matrix.yml here and for
# .github/test-matrix.yml in ModSecurity-nginx (update-test-matrix.sh).

# The runner labels that the lists and the workflows name, per image family
# Windows images also publish explicit Visual Studio labels, such as
# windows-2025-vs2026. Match the complete label wherever runners are read.
windows_labels='windows-[0-9][0-9][0-9][0-9](-vs[0-9][0-9][0-9][0-9])?'
runner_labels="ubuntu-[0-9]+\\.04|macos-[0-9]+|${windows_labels}|xcode-[0-9]+"
images_url="https://github.com/actions/runner-images#available-images"

# Reads what actions/runner-images says about its images into $images, one
# line each:
#  * "label<TAB>status<TAB>link" for each runner label of the "Available
#    Images" table of its README: the status is ga, beta (the row says beta or
#    preview) or deprecated (the row says deprecated); the link is the
#    announcement that the deprecated badge links to, or else the README of
#    the image. The README has had these as links, "[deprecated](issue)", as
#    HTML, "<sup>beta</sup>", as code, "`beta`", and as images,
#    "![Deprecated](https://img.shields.io/...)", in different columns: the
#    words count anywhere in the row, but not in the target of a link
#  * "announced<TAB>label<TAB>issue URL" for each image that an open issue
#    labeled Announcement (only the maintainers of actions/runner-images label
#    issues) says will be deprecated or retired. GitHub posts these months
#    ahead, and does not always mark the image in the table. Either
#     - the title names the image: "[Ubuntu] The Ubuntu 22 based runner images
#       will begin deprecation on ...", "The `macOS 12` Actions runner image
#       will begin deprecation ...", "[macOS] macOS 14 Sonoma retirement: ...",
#       but not a tool on an image ("Deprecation of Clang 14 on Ubuntu 22.04
#       based runner images"). A Windows announcement also applies to an
#       explicit Visual Studio alias when both labels currently link to the
#       same image README.
#     - or the title or text names labels: "The Visual Studio 2026 image labels
#       `windows-2025-vs2026` and `windows-11-vs2026-arm` will begin
#       deprecation on ...", "the deprecation process for `ubuntu-22.04`". Only
#       these labels, not the ones that the text suggests instead.
# Sets images_read=1 when it ends without a failure.
read_images() {
  local readme="$work/runner-images.md" announcements announced aliases

  if ! gh api repos/actions/runner-images/readme -H "Accept: application/vnd.github.raw+json" > "$readme"; then
    echo "::error::could not read the README of actions/runner-images"
    return 0
  fi
  if ! announcements=$(gh api --paginate "repos/actions/runner-images/issues?labels=Announcement&state=open&per_page=100" \
       --jq '.[] | select(.pull_request | not) | [.html_url, .title, (.body // "")] | @tsv'); then
    echo "::error::could not list the announcements of actions/runner-images"
    return 0
  fi
  # the table, with the reference links of the README ("[ubuntu-26.04]: URL")
  images=$(LABELS="$runner_labels" awk '
    BEGIN { labels = "^(" ENVIRON["LABELS"] ")$" }
    NR == FNR {
      if ($0 ~ /^\[[^]]+\]: https:\/\/github\.com\/[^ ]+$/) {
        i = index($0, "]: ")
        ref[substr($0, 2, i - 2)] = substr($0, i + 3)
      }
      next
    }
    /^## / { in_section = ($0 == "## Available Images") }
    in_section && /^\|/ {
      # the row without the targets of its links and without its HTML tags
      text = tolower($0)
      gsub(/\]\([^)]*\)/, "]", text)
      gsub(/<[^>]*>/, " ", text)
      status = "ga"
      if (text ~ /[^a-z]deprecated[^a-z]/) status = "deprecated"
      else if (text ~ /[^a-z](beta|preview)[^a-z]/) status = "beta"
      link = ""
      if (status == "deprecated" && match($0, /\]\(https:\/\/github\.com\/actions\/runner-images\/issues\/[0-9]+\)/))
        link = substr($0, RSTART + 2, RLENGTH - 3)
      else {
        # the column that holds only "[ubuntu-26.04]"
        n = split($0, f, "|")
        for (i = 2; i < n && link == ""; i++) {
          gsub(/^ +| +$/, "", f[i])
          if (f[i] ~ /^\[[^]]+\]$/) link = ref[substr(f[i], 2, length(f[i]) - 2)]
        }
      }
      # the labels are written as `label`
      count = split($0, part, "`")
      for (i = 2; i <= count; i += 2)
        if (part[i] ~ labels) print part[i] "\t" status "\t" link
    }' "$readme" "$readme")
  if ! grep -qE $'\tga\t' <<< "$images"; then
    echo "::error::the Available Images table of actions/runner-images lists no generally available runner label"
    return 0
  fi
  # the announcements of the deprecation or retirement of an image
  announced=$(LABELS="$runner_labels" awk -F'\t' '
    BEGIN {
      labels = "^(" ENVIRON["LABELS"] ")$"
      label = "`[a-z]+-[0-9][a-z0-9.-]*`"
      group = label "((,| and| or|, and|, or) " label ")*"
      rule["verb"] = group "( (runner|image|label)s?)*" \
        " (will|is|are|has|have)( (be|been|being|begin|start|now|also|soon|fully|its|the))*" \
        " (deprecat|retir|unsupported)"
      rule["noun"] = "(deprecation|retirement)( process)? (of|for) (the )?" group
    }
    function announce(image) {
      if (!seen[image "\t" $1]++) print "announced\t" image "\t" $1
    }
    # every part of the announcement that matches a rule, for its labels
    function announce_labels(which,    rest, before, hit, name, count, i) {
      rest = tolower($2 "\\n" $3)  # @tsv writes a newline as \n
      while (match(rest, rule[which])) {
        hit = substr(rest, RSTART, RLENGTH)
        before = substr(rest, 1, RSTART - 1)
        rest = substr(rest, RSTART + RLENGTH)
        # "Clang 14 on `ubuntu-22.04` will be deprecated" and "`ubuntu-22.04`
        # will start the deprecation of Clang 14" are about a tool
        if (which == "verb" && (before ~ /(^|[^a-z])(on|in|from|to|with)( the)? $/ ||
                                rest ~ /^(ion|ement) of /)) continue
        count = split(hit, name, "`")
        for (i = 2; i <= count; i += 2)
          if (name[i] ~ labels) announce(name[i])
      }
    }
    {
      announce_labels("verb")
      announce_labels("noun")
      title = tolower($2)
      if (!match(title, /(ubuntu|macos|windows( server)?)[ `]+[0-9]+(\.[0-9]+)?`?( [a-z]+)? ((based |actions )?runner images? (will|is|are)[a-z ]*(deprecat|retire|unsupported)|retirement)/)) next
      image = substr(title, RSTART, RLENGTH)
      family = image
      sub(/[ `].*/, "", family)
      match(image, /[0-9]+(\.[0-9]+)?/)
      version = substr(image, RSTART, RLENGTH)
      if (family == "ubuntu" && version !~ /\./) version = version ".04"
      announce(family "-" version)
    }' <<< "$announcements")
  if [[ -n "$announced" ]]; then
    images+=$'\n'"$announced"
    # Do not infer aliases from the spelling alone: the generic and explicit
    # Visual Studio labels can name different images. A shared, nonempty
    # image README link confirms that a Windows announcement covers both.
    aliases=$(LABELS="$windows_labels" awk -F'\t' '
      BEGIN { labels = "^(" ENVIRON["LABELS"] ")$" }
      $1 ~ labels && $3 != "" && $3 !~ /\/issues\// { readme[$1] = $3 }
      $1 == "announced" && !($2 in announcement) { announcement[$2] = $3 }
      END {
        for (label in readme) {
          generic = label
          sub(/-vs[0-9]+$/, "", generic)
          if (generic != label && generic in readme && announcement[generic] != "" &&
              readme[generic] == readme[label])
            print "announced\t" label "\t" announcement[generic]
        }
      }' <<< "$images")
    if [[ -n "$aliases" ]]; then
      images+=$'\n'"$aliases"
    fi
  fi
  images_read=1
}

# Prints the status of runner label $1 in $images: ga, beta, deprecated,
# announced (to be deprecated or retired), or removed (not in the table).
image_status() {
  local label="$1"
  LABEL="$label" awk -F'\t' '
    $1 == ENVIRON["LABEL"] { s[$2] = 1 }
    $1 == "announced" && $2 == ENVIRON["LABEL"] { s["announced"] = 1 }
    END {
      if (s["deprecated"]) print "deprecated"
      else if (!s["ga"] && !s["beta"]) print "removed"
      else if (s["announced"]) print "announced"
      else if (s["ga"]) print "ga"
      else print "beta"
    }' <<< "$images"
}

# Prints the link for runner label $1: the announcement of its deprecation or
# retirement, or the README of its image, or the table.
image_link() {
  local label="$1" link
  link=$(LABEL="$label" awk -F'\t' '
    $1 == ENVIRON["LABEL"] && $2 == "deprecated" && $3 ~ /\/issues\// { deprecated = $3 }
    $1 == "announced" && $2 == ENVIRON["LABEL"] && announced == "" { announced = $3 }
    $1 == ENVIRON["LABEL"] && $3 != "" && $3 !~ /\/issues\// && readme == "" { readme = $3 }
    END { print (deprecated != "" ? deprecated : announced != "" ? announced : readme) }' <<< "$images")
  printf '%s\n' "${link:-$images_url}"
}

# Prints why a label of status $1 is dropped, as the change list names it.
drop_reason() {
  local status="$1"
  case "$status" in
    announced) echo "deprecation announced" ;;
    *) echo "$status" ;;
  esac
}

# Prints status $1 as the error messages name it.
status_text() {
  local status="$1"
  case "$status" in
    announced) echo "to be deprecated" ;;
    removed) echo "no longer hosted" ;;
    *) echo "$status" ;;
  esac
}

# Updates the runner labels that match the regular expression $2 in the list
# $1 of the copy $next, and adds the changes to image_entries:
#  * adds each generally available label of the table that is newer than the
#    newest one listed, except those of the list $3, in version order: before
#    the first newer label of the list, or after its last item
#  * then drops each label that was listed and is deprecated, announced or
#    removed, unless the pinned list names it, or that leaves no runner in the
#    list. A listed label may also name its Visual Studio
#    (windows-2025-vs2026); none of these is added.
# Other items of the list stay. Sets list_done=1 when it ends without a
# failure.
update_images() {
  local key="$1" pattern="$2" skip_key="$3"
  local items listed skipped newest_listed remaining label status n width
  local item_n item_width item version listed_pattern

  listed_pattern="^(${pattern})(-vs[0-9]+)?\$"
  items=$(list_items "$next" "$key")
  listed=$(cut -f3 <<< "$items" | grep -E "$listed_pattern") || true
  if [[ -z "$listed" ]]; then
    echo "::error::the ${key} list of ${matrix} names no runner"
    return 0
  fi
  if skipped=$(list_items "$next" "$skip_key"); then
    skipped=$(cut -f3 <<< "$skipped")
  fi
  newest_listed=$(cut -d- -f2 <<< "$listed" | newest)
  remaining=$(grep -c '' <<< "$listed")

  while read -r label; do
    version="${label#*-}"
    if grep -qxF "$label" <<< "$skipped" \
       || [[ "$(image_status "$label")" != ga \
             || "$(printf '%s\n' "$version" "$newest_listed" | newest)" == "$newest_listed" ]]; then
      continue
    fi
    items=$(list_items "$next" "$key")
    n=""
    while IFS=$'\t' read -r item_n item_width item _; do
      width="$item_width"
      if [[ "$item" =~ $listed_pattern \
            && "$(printf '%s\n' "$(cut -d- -f2 <<< "$item")" "$version" | newest)" != "$version" ]]; then
        n="$item_n"
        break
      fi
      n=$((item_n + 1))
    done <<< "$items"
    edit_line insert "$n" "" "$(item_line "$width" "$label" "")" || return 0
    remaining=$((remaining + 1))
    image_entries+=("- add ${label}: $(image_link "$label")")
  done < <(awk -F'\t' '$2 == "ga" { print $1 }' <<< "$images" | grep -E "^(${pattern})\$" | sort -u -V)

  while read -r label; do
    status=$(image_status "$label")
    if ! is_retired "$status"; then
      continue
    fi
    if is_pinned "$label"; then
      report_runner "$matrix" "the ${key} list of ${matrix} holds" "$label"
      continue
    fi
    if [[ "$remaining" -le 1 ]]; then
      echo "::error::${label} is $(status_text "$status") ($(image_link "$label")), but dropping it would leave no runner in the ${key} list, and there is no newer image to add: change ${matrix} by hand"
      return 0
    fi
    items=$(list_items "$next" "$key")
    n=$(LABEL="$label" awk -F'\t' '$3 == ENVIRON["LABEL"] { print $1; exit }' <<< "$items")
    edit_line delete "$n" "$(line_of "$n")" "" || return 0
    remaining=$((remaining - 1))
    image_entries+=("- drop ${label} ($(drop_reason "$status")): $(image_link "$label")")
  done <<< "$listed"
  list_done=1
}

# Whether status $1 is that of an image that no job should run on any more.
is_retired() {
  local status="$1"
  [[ "$status" == deprecated || "$status" == announced || "$status" == removed ]]
}

# Whether the pinned list names runner label $1.
is_pinned() {
  local label="$1"
  grep -qxF "$label" <<< "$pinned"
}

# Reports runner label $3, if it is deprecated, announced or removed, for a
# change of file $1 by hand, and sets fixed_failed=1; only warns about a pinned
# label. $2 is the start of the message, up to the label.
report_runner() {
  local file="$1" subject="$2" label="$3" status
  status=$(image_status "$label")
  if ! is_retired "$status"; then
    return 0
  fi
  if is_pinned "$label"; then
    echo "::warning file=${file}::${subject} ${label}, which is $(status_text "$status") ($(image_link "$label")); the ${pinned_key} list of ${matrix} keeps it"
  else
    echo "::error file=${file}::${subject} ${label}, which is $(status_text "$status") ($(image_link "$label")): change it by hand"
    fixed_failed=1
  fi
}

# Reports the retired images that the update does not replace: those that a
# workflow names itself, in the values of "runs-on" and "os" (a label, a list
# or an expression; yq leaves out the comments), and those of the entries of
# ${matrix} that are no list. Also sets fixed_failed=1 when a file cannot be
# read.
check_fixed_jobs() {
  local path file fixed key label
  for path in "$root"/.github/workflows/*.yml; do
    file="${path#"$root"/}"
    if ! fixed=$(yq -o=json -I=0 '.' "$path" | jq -r --arg labels "^(${runner_labels})\$" '
         [.jobs | .. | objects | .["runs-on"], .os | .. | strings
          | splits("[^A-Za-z0-9.-]+") | select(test($labels))] | unique[]'); then
      echo "::error file=${file}::could not read the runners of ${file}"
      fixed_failed=1
      continue
    fi
    while read -r label; do
      [[ -n "$label" ]] || continue
      report_runner "$file" "a job of ${file} runs on" "$label"
    done <<< "$fixed"
  done
  if ! fixed=$(yq -o=json -I=0 '.' "$root/$matrix" | jq -r --arg labels "^(${runner_labels})\$" '
       to_entries[] | select((.value | type) == "string") | select(.value | test($labels))
       | "\(.value)\t\(.key)"'); then
    echo "::error file=${matrix}::could not read the runners of ${matrix}"
    fixed_failed=1
    return 0
  fi
  while IFS=$'\t' read -r label key; do
    [[ -n "$label" ]] || continue
    report_runner "$matrix" "\"${key}:\" of ${matrix} is" "$label"
  done <<< "$fixed"
}

# The pcre1 list names linux images: drops from the copy $next the images
# that the linux list dropped (in image_entries). Sets list_done=0 when the
# list would be left empty.
drop_pcre1() {
  local label items n
  while read -r label; do
    # validate_matrix has passed: there is no such list
    if ! items=$(list_items "$next" "$pcre1_key"); then
      return 0
    fi
    n=$(LABEL="$label" awk -F'\t' '$3 == ENVIRON["LABEL"] { print $1; exit }' <<< "$items")
    if [[ -z "$n" ]]; then
      continue
    fi
    if [[ "$(grep -c '' <<< "$items")" -le 1 ]]; then
      echo "::error::the linux list drops ${label}, but it is the last runner of the ${pcre1_key} list, the only Linux build with PCRE1: change ${matrix} by hand"
      list_done=0
      return 0
    fi
    if ! edit_line delete "$n" "$(line_of "$n")" ""; then
      list_done=0
      return 0
    fi
  done < <(printf '%s\n' "${image_entries[@]}" | sed -n 's/^- drop \([^ ]*\) .*$/\1/p')
}

entries=()
failed=0

# An invalid starting matrix cannot be made safe by updating unrelated lists.
validate_matrix "$work/stage.0" || exit 1

# the images that are kept on purpose, one per line
if pinned=$(list_items "$work/stage.0" "$pinned_key"); then
  pinned=$(cut -f3 <<< "$pinned")
fi

images=""
images_read=0
fixed_failed=0
read_images

# the key of each list and the runner labels it holds
lists=("linux:" 'ubuntu-[0-9]+\.04' "macos:" 'macos-[0-9]+' "windows:" 'windows-[0-9][0-9][0-9][0-9]')
for ((i = 0; i < ${#lists[@]}; i += 2)); do
  key="${lists[i]}"
  list_done=0
  image_entries=()
  # validate_matrix has passed: this branch has no such list
  if ! list_items "$work/stage.$stage" "$key" > /dev/null; then
    continue
  fi
  if [[ "$images_read" -eq 1 ]]; then
    new_copy
    update_images "$key" "${lists[i + 1]}" "$ignore_key"
    if [[ "$list_done" -eq 1 && "$key" == "linux:" ]]; then
      drop_pcre1
    fi
  fi
  if [[ "$list_done" -ne 1 ]]; then
    echo "::error::the ${key%:} runners stay as they are"
    failed=1
  elif [[ "${#image_entries[@]}" -gt 0 ]]; then
    stage=$copies
    entries+=("${image_entries[@]}")
  else
    echo "${key%:}: the list holds the images that GitHub hosts"
  fi
done

if [[ "$images_read" -eq 1 ]]; then
  check_fixed_jobs
fi
if [[ "$fixed_failed" -ne 0 ]]; then
  failed=1
fi

# runner-matrix.yml first, then the list: update-runners.yml commits nothing
# without a list.
if [[ "${#entries[@]}" -gt 0 ]]; then
  validate_matrix "$work/stage.$stage" || exit 1
  cp "$work/stage.$stage" "$root/$matrix"
  printf '%s\n' "${entries[@]}" > "$changes.part"
  mv "$changes.part" "$changes"
fi

exit "$failed"
