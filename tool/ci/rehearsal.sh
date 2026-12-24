#!/usr/bin/env bash
# What a night's rehearsal of a release found (S586): release.yml's last job
# runs it, once every platform's has ended:
#
#   tool/ci/rehearsal.sh <folder>
#
# <folder>, made when it isn't there, gets:
#   finding.json  what the night's script reads: an entry for each platform
#                 whose job ran to its end, linux, windows, mac or iphone, by
#                 its name, with its failures, none for one that was built:
#                   {"name": "windows", "failures":
#                     [{"name": "Windows' package", "words": "…"}]}
#                 A failure is named by the step that failed, and its words
#                 are the last 20 lines up to its first error. A platform
#                 with no entry wasn't tried, or GitHub stopped it;
#   finding.md    the same for a person, those with no entry too.
#
# It reads the run it's in, GITHUB_RUN_ID, on GITHUB_SHA, through `gh`,
# which needs GH_TOKEN and GH_REPO. It ends well whatever it found: GitHub
# writes to the owner about each run that fails.
set -euo pipefail

if [ $# -ne 1 ] || [ -z "$1" ]; then
  echo "usage: rehearsal.sh <folder>" >&2
  exit 2
fi
mkdir -p "$1"
commit=${GITHUB_SHA:0:8}

# A line for each job: its name, its id, how it ended, and the step that
# failed, if one did.
jobs=$(gh run view "$GITHUB_RUN_ID" --json jobs --jq '.jobs[]
  | [.name, .databaseId, .conclusion,
      (first(.steps[] | select(.conclusion == "failure") | .name) // "its job")]
  | join("|")')

# What the job $1 said last, up to its first error. Each line of a log starts
# with its time.
last_words() {
  gh api "repos/$GH_REPO/actions/jobs/$1/logs" 2> /dev/null |
    sed 's/^[0-9-]*T[0-9:.]*Z //' |
    awk '!ended { print } /^##\[error\]/ { ended = 1 }' | tail -n 20
}

entries='' rows='' ends='' lost=''
for platform in linux windows mac iphone; do
  IFS='|' read -r _ id ended step \
    <<< "$(grep "^$platform|" <<< "$jobs" || echo "$platform||missing|")"
  case $ended in
    success)
      entries+=$(jq -n --arg name "$platform" '{$name, failures: []}')
      rows+="| $platform | built |"$'\n'
      continue
      ;;
    failure)
      words=$(last_words "$id") || words="Its log couldn't be read."
      entries+=$(jq -n --arg name "$platform" --arg step "$step" \
        --arg words "$words" '{$name, failures: [{name: $step, $words}]}')
      rows+="| $platform | **not built:** it failed at $step |"$'\n'
      ends+=$'\n'"## $platform"$'\n\n''```'$'\n'"$words"$'\n''```'$'\n'
      ;;
    skipped)
      # Windows' alone, which waits for what Linux's keeps.
      rows+="| $platform | **not tried:** it takes the server that Linux's job builds |"$'\n'
      ;;
    *) rows+="| $platform | **not built:** its job ended as $ended |"$'\n' ;;
  esac
  lost+="${lost:+, }$platform"
done

jq -s . <<< "$entries" > "$1/finding.json"
{
  if [ -z "$lost" ]; then
    echo "**Every platform's app was built from $commit.**"
  else
    echo "**Not built from $commit: $lost.**"
  fi
  printf '\n| Platform | The night'\''s build |\n|---|---|\n%s%s' "$rows" "$ends"
} > "$1/finding.md"
