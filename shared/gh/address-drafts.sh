set -euo pipefail

if [[ $1 == --start ]]; then
  # Run network operations in the new session so the review stays responsive.
  repo=$2 number=$3 head=$4
  pr=$(gh api "repos/$repo/pulls/$number")
  if ! jq -e --arg head "$head" '.state == "open" and .head.sha == $head and .head.repo != null' <<< "$pr" >/dev/null; then
    echo "PR closed, unavailable, or updated. Reload the review before addressing drafts." >&2
    exit 1
  fi
  source_repo=$(jq -r '.head.repo.full_name' <<< "$pr")
  branch=$(jq -r '.head.ref' <<< "$pr")
  gh repo clone "$source_repo" checkout -- --single-branch --branch "$branch" --filter=blob:none
  cd checkout
  if [[ $(git rev-parse HEAD) != "$head" ]]; then
    echo "PR head changed during checkout. Reload the review." >&2
    exit 1
  fi
  exec codex "Address my local tuicr drafts for https://github.com/$repo/pull/$number at $head.
Read ../drafts.json for the snapshot. Match old and new lines to the PR diff. Answer questions here.
Commit requested fixes and push to the current branch's upstream on origin only after checking the PR is still open and its source repository, branch and head commit still match this checkout's original upstream and $head. Stop on drift or denied access. Never force push.
Keep draft text private. Do not post comments or reviews, create another PR, or merge."
fi

slug=$1 head=$2 author=$3 session=$4
if [[ ! $head =~ ^[0-9a-f]{40}$ || ! $slug =~ ^gh:([a-zA-Z0-9_.-]+/[a-zA-Z0-9_.-]+)/pr/([0-9]+)$ ]]; then
  echo "Open a github.com PR first." >&2
  exit 1
fi
repo=${BASH_REMATCH[1]} number=${BASH_REMATCH[2]}
root="${XDG_STATE_HOME:-$HOME/.local/state}/tuicr-address"
mkdir -p "$root"
review=$(mktemp -d "$root/${repo##*/}-$number.XXXXXXXX")
trap 'rm -f "$review/drafts.json"; rmdir "$review"' EXIT
tuicr review comments --session "$session" |
  jq -e --arg author "$author" 'map(select(.author == $author and .lifecycle_state == "local_draft")) | if length == 0 then error("No local drafts to address") else . end' > "$review/drafts.json"
label="address-${review##*/}"
rex new "$label" --cwd "$review" --keep-open -- "$0" --start "$repo" "$number" "$head" >/dev/null
trap - EXIT
echo "Started Rex session $label"
