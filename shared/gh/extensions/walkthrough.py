"""Run in tuicr's e2e harness with TUICR_GUIDE pointing to guide.py."""
import os
import sys
from pathlib import Path

from e2e import Scenario, repos, scenario


@scenario
def main(s: Scenario) -> None:
    guide = Path(os.environ["TUICR_GUIDE"]).resolve()
    bindir = s.dir / "bin"
    bindir.mkdir(parents=True, exist_ok=True)

    def script(name: str, contents: str) -> Path:
        path = bindir / name
        path.write_text(f"#!{sys.executable}\n" + contents)
        path.chmod(0o700)
        return path

    # Fake the Rex process boundary and agent, never the extension itself.
    script("rex", """
import subprocess, sys
if sys.argv[1] == 'block':
    sys.exit(1)
assert sys.argv[1:4] == ['split', '-b', 'source']
subprocess.Popen(sys.argv[sys.argv.index('--')+1:], stdout=subprocess.DEVNULL)
""")
    script("codex", """
import json, sys
if sys.argv[1] == "resume":
    assert sys.argv[-1] == '11111111-1111-4111-8111-111111111111'
    sys.exit(0)
assert 'read-only' in sys.argv
prompt = sys.stdin.read()
assert "hello from the PR" in prompt
items = [{"title":"Overview","body":"A new greeting"},
         {"title":"Entry","body":"The function starts here",
          "anchor":{"path":"src/greet.rs","from":1,"to":1,"side":"new"}}]
print(json.dumps({"type":"thread.started","thread_id":"11111111-1111-4111-8111-111111111111"}))
print(json.dumps({"type":"item.completed","item":{"type":"agent_message","text":json.dumps(items)}}))
""")
    wrapper = script("launch", f"""
import os, sys
os.environ["PATH"] = "{bindir}:" + os.environ["PATH"]
os.environ.pop("TUICR_GUIDE_AGENT", None)
os.execv(sys.executable, [sys.executable, "{guide}"])
""")
    # Prove the core also accepts a non-agent program.
    other = script("other", """
import json, sys
q = json.load(sys.stdin)
assert q["comparison"]["base"] == "a"*40 and q["comparison"]["head"] == "b"*40
assert "line from commit B" in q["diff"] and "hello from the PR" not in q["diff"]
print(json.dumps({"version":1,"request":q["request"],"items":[{"title":"CI","body":"Test failed"}]}))
""")
    repos.write(s.dir / "config/tuicr/config.toml", f"""
[extensions]
guide = "{wrapper}"
ci = "{other}"
[keys.normal]
"<leader>ag" = "extension:guide"
"<leader>ac" = "extension:ci"
"]g" = "extension:next"
"[g" = "extension:previous"
"<leader>ah" = "extension:hide"
"<leader>ad" = "extension:draft"
""")
    tui = s.pr_open(keep=True, env={"REX_BLOCK":"source"})
    tui.keys(";ag").wait_for("Guide ready")
    tui.keys("]g").wait_for("A new greeting")
    tui.keys("]g").wait_for("The function starts here").cursor_on("1[╭ ]▌ pub fn greet")
    tui.keys(";ad").wait_for("^ COMMENT ").wait_for("The function starts here")
    assert not tui._saved_comments()
    tui.keys("Enter").wait_saved_comment("Entry\n\nThe function starts here")
    tui.keys("[g").wait_for("A new greeting")
    tui.keys(";ah").wait_gone("A new greeting")
    tui.keys(";k").keys("j", "Enter").wait_for("line from commit B")
    tui.keys("]g").wait_for("No extension results")
    tui.keys(";ac").wait_for("Results ready")
    tui.keys("]g").wait_for("Test failed")
    tui.quit()
