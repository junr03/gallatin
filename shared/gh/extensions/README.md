# Guided PR review in tuicr

Open a PR in Rex with `tuicr pr owner/repo#123` or press `d` in gh-dash.
Select the commits you want to understand, then press `;ag`. This sends the
loaded PR diff to the configured guide. The default guide uses Codex. Only
start it on code you can share with that agent.

| Keys | Effect |
| --- | --- |
| `;ag` | Start a guide in a split or focus its existing conversation |
| `]g`, `[g` | Open or cycle through results, jumping to exact anchors |
| `;aj`, `;ak` | Scroll the explanation down or up |
| `;ah` | Hide the panel |
| `;ax` | Stop waiting and forget the block association |
| `;ad` | Open an editable draft from the current result. Review it before saving. |
| `;aa` | Start the existing address workflow for **all** your saved local drafts on this PR |

The first stop opens on demand. A reply never moves your cursor on arrival.
A text-only stop can become a review-level draft. For anchored stops, leave
the cursor at the target line to draft there. A result alone never becomes a
draft, changes review marks or goes to the forge. The separate address
workflow can commit and push fixes.

Changing the comparison clears results and requires another explicit start.
Rex blocks have independent lifetimes. Close an old block yourself if you
no longer need it. Canceling the wait does not stop an agent already running
in Rex. Each tuicr instance has its own block association.

## How the guide works

Gallatin applies `tuicr.patch` and copies `host.rs` into the pinned tuicr
source. The host knows nothing about Rex or coding agents. Home Manager
registers `guide.py` as a separate program.

The guide opens a Rex split on the same host. A private Unix socket carries
the snapshot and the reply. The default adapter runs Codex in a temporary
directory with a read-only sandbox, no approval requests and user config
disabled for generation. It resumes that exact thread interactively with
the read-only sandbox and approvals disabled. Normal Codex session retention
and interactive configuration still apply. Use that block for questions.
The guide sees the loaded hunks, not a checkout, draft text or hidden source
outside those hunks. Files filtered only in the UI can still be in the snapshot.

Set `TUICR_GUIDE_AGENT` to a trusted executable to replace Codex. It receives
the request on stdin and one argument, a writable file descriptor number.
Write one newline-terminated JSON array of items to that descriptor, then
close it. The adapter can remain interactive in its block. It is responsible
for its own access controls.

## Write another extension

Add a trusted executable to the user's tuicr configuration and bind a key.
The host launches it directly with the user's privileges. There is no
extension sandbox. Never register executables from the PR under review.

```toml
[extensions]
checks = "/absolute/path/to/show-checks"

[keys.normal]
"<leader>ac" = "extension:checks"
```

Read one UTF-8 JSON object from stdin. The example abbreviates IDs and SHAs.

```json
{
  "version": 1, "request": "r", "view": "v", "action": "checks",
  "comparison": {"slug":"gh:owner/repo/pr/123","base":"abc","head":"def","pr_head":"fed"},
  "selection": {"path":"a.rs","side":"new","from":2,"to":2},
  "item": null,
  "diff": "file \"a.rs\"\n0 2 fn run() {}\n"
}
```

The request ID is unique per invocation. The view ID scopes a conversation.
`base` and `head` reflect the loaded range, while `pr_head` identifies the
whole PR. Selection and the zero-based visible item index can be null.
Rows carry old and new line numbers, with zero for an absent side. Use the
JSON-quoted display path after each file marker, including for renamed files.

Print one reply to stdout and exit successfully. Echo the request ID.
`message` alone preserves previous results. A nonempty `items` array replaces
them. Each item has a title, body and optional inclusive anchor. The host
shows a warning if the path or range is unavailable.

```json
{
  "version": 1, "request": "r", "message": "One failure",
  "items": [{"title":"CI","body":"The greeting test failed.",
             "anchor":{"path":"a.rs","side":"new","from":2,"to":2}}]
}
```

This first version supports PR mode, one pending request and one collection
per view. It caps the numbered diff at 2 MiB, the reply at 256 KiB and
the collection at 128 items. Titles and bodies allow 200 and 4096 UTF-8
bytes respectively. Use plain text. The host stops waiting after 15 minutes.
The reserved action names are next, previous, hide, cancel, draft, up and down.

## Test

From a checkout of the pinned tuicr source with Python 3.14, tmux and
the upstream test dependencies available, run the following with
`EXT` pointing to this directory and `TUICR_BIN` pointing to the patched binary.

```sh
scenarios=$(mktemp -d)
mkdir -p "$scenarios/pr"
cp "$EXT/walkthrough.py" "$scenarios/pr/walkthrough.py"
E2E_SCENARIO_DIR="$scenarios" TUICR_GUIDE="$EXT/guide.py" \
  TUICR_BIN="$TUICR_BIN" python3 e2e/run.py pr/walkthrough
```

The scenario uses a fake forge, Rex and Codex. It also invokes an unrelated
CI example against a narrowed comparison. Rust unit tests in the host run
with tuicr's test suite.
