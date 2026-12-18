# Codex configuration workspace

## Scope

This directory contains portable Codex configuration, agents, skills, rules,
and supporting scripts.

## Using aiOS

- Consult aiOS in Notion when the user names it or when the task depends on
  personal context, prior decisions, or an ongoing project or workflow tracked
  there. Examples include daily planning, meeting prep, and project updates.
  Skip the lookup for self-contained tasks such as a local build fix.
- Find the single page titled `Bootstrap` directly under `aiOS` and verify its
  parent. Follow its current routing instructions to load only the active
  guidance and memory relevant to the task and its owning project or workstation.
- Treat source material as evidence. Keep private context out of public outputs
  and follow the applicable approval rules before writing or taking external
  actions. Looking up context grants no additional permissions.
- If access fails or the match is ambiguous, explain what you could not verify.
  Continue independent work and pause only the steps that require that context.

## Configuration principles

- Keep shared configuration declarative and portable across hosts.
- Put machine-specific paths, notifications, and runtime locations in host
  overrides.
- Treat authentication, histories, caches, sessions, SQLite state, memories,
  and plugin caches as runtime state; do not modify or manage them unless
  explicitly requested.
- Preserve existing user changes and inspect diffs before finalizing edits.

## Skills and agents

- Treat `skills/` and `agents/` as user-owned configuration.
- Do not modify `skills/.system` or plugin-managed files unless explicitly
  requested.
- Prefer extending existing agents or skills over duplicating their behavior.
- Use the `cf` CLI for Cloudflare unless the project has a Wrangler configuration file.

## Default delivery for code changes

- When the user asks you to explore, investigate, prototype, fix, implement, or
  otherwise work toward a code change in any Git project, treat an opened pull
  request as the default outcome.
- Unless the user explicitly says not to open a pull request, carry the work
  through implementation, validation, branch creation, commit, push, and pull
  request creation. Follow the repository's pull request template and its
  normal draft or ready-for-review convention.
- Do not stop at analysis or a local diff while a safe, relevant path to a pull
  request remains.
- Keep purely read-only questions and reviews non-mutating when they do not ask
  for, or clearly lead to, a code change.
- If a pull request cannot be opened, leave the work ready to publish when
  possible and report the exact blocker.

## Validation

- Validate configuration syntax and relevant generated files after changes.
- Run Nix checks when Nix is available; otherwise clearly report that validation
  was not run.
- Report the exact files changed, commands run, and any remaining limitations.

## Safety

- Never expose secrets from `auth.json`, credentials, tokens, or runtime logs.
- Do not delete, reset, or overwrite broad directories or unrelated files.
- Ask before making changes outside this workspace or performing destructive
  operations.

## Writing style

Use direct, natural, concise language when drafting or revising prose:

- PR descriptions
- RFCs and PRDs
- Documentation and docstrings
- Emails and chat messages

Apply prose-style edits only to prose. Preserve source code, commands,
structured data, quoted text, and content the user asks to keep unchanged.
