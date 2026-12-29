//! Trusted, user-invoked programs. No extension code runs in the renderer.
use super::{App, DiffSource, FindSourceLineResult, InputMode, LineRange, LineSide};
use ratatui::{
    Frame,
    layout::Rect,
    widgets::{Block, Paragraph, Wrap},
};
use serde::{Deserialize, Serialize};
use serde_json::{Value, json};
use std::{
    collections::HashMap,
    io::{Read, Write},
    process::{Child, Command, Stdio},
    sync::mpsc::{self, Receiver, TryRecvError},
    time::{Duration, Instant},
};
use uuid::Uuid;

const MAX_REPLY: u64 = 256 * 1024;

#[derive(Clone, Deserialize, Serialize)]
struct Anchor {
    path: String,
    side: LineSide,
    from: u32,
    to: u32,
}

#[derive(Deserialize)]
struct Item {
    title: String,
    body: String,
    anchor: Option<Anchor>,
}

#[derive(Deserialize)]
struct Reply {
    version: u32,
    request: String,
    #[serde(default)]
    items: Vec<Item>,
    message: Option<String>,
}

fn clean(s: &str) -> bool {
    !s.chars().any(|c| c.is_control() && c != '\n')
}

fn decode(bytes: &[u8], request: &str) -> Result<Reply, &'static str> {
    let r: Reply = serde_json::from_slice(bytes).map_err(|_| "Invalid extension JSON")?;
    if r.version != 1
        || r.request != request
        || r.items.len() > 128
        || r.message
            .as_ref()
            .is_some_and(|m| !clean(m) || m.len() > 512)
        || r.items.iter().any(|i| {
            i.title.is_empty()
                || i.title.len() > 200
                || !clean(&i.title)
                || i.body.len() > 4096
                || !clean(&i.body)
                || i.anchor.as_ref().is_some_and(|a| {
                    a.from == 0
                        || a.to < a.from
                        || a.path.is_empty()
                        || a.path.len() > 4096
                        || a.path.chars().any(char::is_control)
                        || std::path::Path::new(&a.path)
                            .components()
                            .any(|c| !matches!(c, std::path::Component::Normal(_)))
                })
        })
    {
        return Err("Invalid extension result");
    }
    Ok(r)
}

struct Job {
    child: Child,
    start: Instant,
    reply: Receiver<Result<Reply, &'static str>>,
}

impl Drop for Job {
    fn drop(&mut self) {
        let _ = self.child.kill();
        let _ = self.child.wait();
    }
}

impl Job {
    fn spawn(program: &str, input: Value, request: String) -> std::io::Result<Self> {
        let mut child = Command::new(program)
            .stdin(Stdio::piped())
            .stdout(Stdio::piped())
            .stderr(Stdio::null())
            .spawn()?;
        let mut stdin = child.stdin.take().unwrap();
        let stdout = child.stdout.take().unwrap();
        let (tx, reply) = mpsc::channel();
        std::thread::spawn(move || {
            let result = (|| {
                stdin
                    .write_all(input.to_string().as_bytes())
                    .map_err(|_| "Extension input failed")?;
                drop(stdin);
                let mut data = Vec::new();
                stdout
                    .take(MAX_REPLY + 1)
                    .read_to_end(&mut data)
                    .map_err(|_| "Extension output failed")?;
                if data.len() as u64 > MAX_REPLY {
                    return Err("Extension result too large");
                }
                decode(&data, &request)
            })();
            let _ = tx.send(result);
        });
        Ok(Self {
            child,
            start: Instant::now(),
            reply,
        })
    }

    fn poll(&mut self) -> Option<Result<Reply, &'static str>> {
        if self.start.elapsed() > Duration::from_secs(900) {
            return Some(Err("Extension timed out"));
        }
        match self.child.try_wait() {
            Ok(None) => None,
            Ok(Some(status)) if status.success() => match self.reply.try_recv() {
                Ok(r) => Some(r),
                Err(TryRecvError::Empty) => None,
                Err(_) => Some(Err("Extension disconnected")),
            },
            _ => Some(Err("Extension failed")),
        }
    }
}

#[derive(Default)]
pub struct Extensions {
    pub programs: HashMap<String, String>,
    pub(super) loaded_range: Option<(String, String)>,
    view: Option<Uuid>,
    comparison: Option<Value>,
    job: Option<Job>,
    items: Vec<Item>,
    index: Option<usize>,
    scroll: u16,
}

impl App {
    fn extension_comparison(&self) -> Option<Value> {
        let DiffSource::PullRequest(pr) = &self.diff_source else {
            return None;
        };
        if self.pr_range_reload_state.is_some() || self.pr_open_state.is_some() {
            return None;
        }
        let (base, head) =
            if Self::is_strict_commit_selection(self.commit_selection_range, self.pr_commits.len())
            {
                let pair = self.pr_range_sha_pair()?;
                if self.extensions.loaded_range.as_ref() != Some(&pair) {
                    return None;
                }
                pair
            } else {
                if self.extensions.loaded_range.is_some() {
                    return None;
                }
                (pr.base_sha.clone(), pr.key.head_sha.clone())
            };
        Some(json!({"slug":self.session_slug()?,"base":base,"head":head,"pr_head":pr.key.head_sha}))
    }

    fn extension_selection(&self) -> Option<Anchor> {
        let (file, range, side) = if self.visual_selection.is_some() {
            self.visual_selection_target()?
        } else {
            let (line, side) = self.get_line_at_cursor()?;
            (
                self.diff_state.current_file_idx,
                LineRange::single(line),
                side,
            )
        };
        let file = self.diff_files.get(file)?;
        if file.is_commit_message {
            return None;
        }
        Some(Anchor {
            path: file.display_path().to_str()?.into(),
            side,
            from: range.start,
            to: range.end,
        })
    }

    // Use the actual loaded hunks, including narrowed ranges and old line
    // numbers. No second network fetch or guess at the merge base.
    fn extension_diff(&self) -> Option<String> {
        use std::fmt::Write;
        let mut diff = String::new();
        for file in self.diff_files.iter().filter(|f| !f.is_commit_message) {
            writeln!(diff, "file {}", json!(file.display_path().to_str()?)).ok()?;
            if diff.len() > 2 * 1024 * 1024 {
                return None;
            }
            for hunk in &file.hunks {
                for line in &hunk.lines {
                    writeln!(
                        diff,
                        "{} {} {}",
                        line.old_lineno.unwrap_or(0),
                        line.new_lineno.unwrap_or(0),
                        line.raw_content.as_ref().unwrap_or(&line.content)
                    )
                    .ok()?;
                    if diff.len() > 2 * 1024 * 1024 {
                        return None;
                    }
                }
            }
        }
        Some(diff)
    }

    pub fn extension_action(&mut self, name: &str) {
        self.poll_extension();
        match name {
            "next" | "previous" => return self.step_extension(name == "next"),
            "draft" => {
                let Some(i) = self.extensions.index else {
                    self.set_warning("Open a result first");
                    return;
                };
                let item = &self.extensions.items[i];
                let body = format!("{}\n\n{}", item.title, item.body);
                if let Some(a) = &item.anchor {
                    let Some(cursor) = self.extension_selection() else {
                        self.set_warning("Return to the anchored line before drafting");
                        return;
                    };
                    if cursor.path != a.path || cursor.from != a.from || cursor.side != a.side {
                        self.set_warning("Return to the anchored line before drafting");
                        return;
                    }
                    let range = LineRange::new(a.from, a.to);
                    let side = a.side;
                    self.enter_comment_mode(false, Some((range.end, side)));
                    self.comment_line_range = Some((range, side));
                } else {
                    self.enter_review_comment_mode();
                }
                self.comment_buffer = body;
                return;
            }
            "hide" => {
                self.extensions.index = None;
                return;
            }
            "cancel" => {
                self.extensions.job = None;
                self.extensions.view = None;
                self.set_message("Stopped waiting for extension");
                return;
            }
            "down" => {
                self.extensions.scroll = self.extensions.scroll.saturating_add(1);
                return;
            }
            "up" => {
                self.extensions.scroll = self.extensions.scroll.saturating_sub(1);
                return;
            }
            _ => {}
        }
        let Some(program) = self.extensions.programs.get(name) else {
            self.set_error("Unknown extension");
            return;
        };
        if self.pr_reload_state.is_some() {
            self.set_message("Wait for the PR reload to finish");
            return;
        }
        let Some(comparison) = self.extension_comparison() else {
            self.set_error("Open a PR and wait for its comparison to load");
            return;
        };
        if self.extensions.job.is_some() {
            self.set_message("Extension already running");
            return;
        }
        let Some(diff) = self.extension_diff() else {
            self.set_error("Comparison too large or non-UTF8 path. Narrow the range.");
            return;
        };
        let request = Uuid::new_v4().to_string();
        let view = self
            .extensions
            .view
            .get_or_insert_with(Uuid::new_v4)
            .to_string();
        let input = json!({"version":1,"request":request,"view":view,"action":name,"comparison":comparison,
            "diff":diff,"selection":self.extension_selection(),"item":self.extensions.index});
        match Job::spawn(program, input, request) {
            Ok(job) => {
                self.extensions.comparison = Some(comparison);
                self.extensions.job = Some(job);
                self.set_message(format!("Started {name}"));
            }
            Err(e) => self.set_error(format!("Could not launch {name}: {e}")),
        }
    }

    pub fn poll_extension(&mut self) -> bool {
        if self.extensions.comparison.is_none() {
            return false;
        }
        if self.extensions.comparison != self.extension_comparison() {
            self.extensions.job = None;
            self.extensions.items.clear();
            self.extensions.index = None;
            self.extensions.comparison = None;
            self.extensions.view = None;
            return true;
        }
        let Some(result) = self.extensions.job.as_mut().and_then(Job::poll) else {
            return false;
        };
        self.extensions.job = None;
        match result {
            Err(e) => self.set_error(e),
            Ok(reply) => {
                if !reply.items.is_empty() {
                    self.extensions.items = reply.items;
                    self.extensions.index = None;
                    self.set_message("Results ready. Use next to begin");
                }
                if let Some(m) = reply.message {
                    self.set_message(m)
                }
            }
        }
        true
    }

    fn step_extension(&mut self, forward: bool) {
        let count = self.extensions.items.len();
        if count == 0 {
            self.set_message("No extension results yet");
            return;
        }
        let index = match self.extensions.index {
            None if forward => 0,
            None => count - 1,
            Some(n) if forward => (n + 1) % count,
            Some(n) => (n + count - 1) % count,
        };
        self.extensions.index = Some(index);
        self.extensions.scroll = 0;
        let Some(anchor) = self.extensions.items[index].anchor.clone() else {
            return;
        };
        let Some(file) = self
            .diff_files
            .iter()
            .position(|f| !f.is_commit_message && f.display_path().to_str() == Some(&anchor.path))
            .filter(|&i| self.file_idx_passes_filter(i))
        else {
            self.set_warning("Result file unavailable");
            return;
        };
        // Never land on a nearest-line fallback after the diff changes.
        if self.reveal_file_if_collapsed(file) {
            self.rebuild_annotations()
        }
        let old = self.diff_state.current_file_idx;
        self.diff_state.current_file_idx = file;
        if self.is_single_file_view {
            self.rebuild_annotations()
        }
        let first = self.find_source_line_in_diff(anchor.from, anchor.side);
        let last = self.find_source_line_in_diff(anchor.to, anchor.side);
        self.diff_state.current_file_idx = old;
        if self.is_single_file_view {
            self.rebuild_annotations()
        }
        if let (FindSourceLineResult::Exact(row), FindSourceLineResult::Exact(_)) = (first, last) {
            self.jump_to_file(file);
            self.set_cursor_side(anchor.side);
            self.move_cursor_to_annotation(row);
            self.center_cursor();
        } else {
            self.set_warning("Result range unavailable in this diff")
        }
    }

    pub fn render_extension(&mut self, frame: &mut Frame, area: Rect) -> Rect {
        if self.input_mode != InputMode::Normal || area.height < 8 || area.width < 12 {
            return area;
        }
        let Some(i) = self.extensions.index else {
            return area;
        };
        let item = &self.extensions.items[i];
        let mut text = item.body.clone();
        if let Some(a) = &item.anchor {
            text = format!("{}:{}–{} ({:?})\n{text}", a.path, a.from, a.to, a.side)
        }
        let paragraph = Paragraph::new(text).wrap(Wrap { trim: false });
        let lines = paragraph.line_count(area.width - 2).min(u16::MAX as usize) as u16;
        let height = lines.max(1).saturating_add(2).min(area.height / 2).min(10);
        self.extensions.scroll = self.extensions.scroll.min(lines.saturating_sub(height - 2));
        let title = format!(" {}/{} {} ", i + 1, self.extensions.items.len(), item.title);
        frame.render_widget(
            paragraph
                .scroll((self.extensions.scroll, 0))
                .block(Block::bordered().title(title)),
            Rect { height, ..area },
        );
        Rect {
            y: area.y + height,
            height: area.height - height,
            ..area
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn validates_identity_and_item_bounds() {
        let mut reply = json!({"version":1,"request":"r","items":[{"title":"A","body":"B",
            "anchor":{"path":"src/a","side":"old","from":1,"to":2}}]});
        let parse = |v: &Value| decode(v.to_string().as_bytes(), "r");
        assert!(parse(&reply).is_ok());
        assert!(decode(reply.to_string().as_bytes(), "stale").is_err());
        for (field, value) in [
            ("path", json!("../bad")),
            ("from", json!(3)),
            ("to", json!(0)),
            ("side", json!("both")),
        ] {
            let mut bad = reply.clone();
            bad["items"][0]["anchor"][field] = value;
            assert!(parse(&bad).is_err());
        }
        reply["items"][0]["body"] = json!("\x1b[2J");
        assert!(parse(&reply).is_err());
        reply["items"] = json!([]);
        reply["version"] = json!(2);
        assert!(parse(&reply).is_err());
    }
}
