# Shared agent skills

Import this Home Manager module on macOS or Linux to install the shared skill
list under `~/.agents/skills`. It includes pinned sources for
[Cloudflare](https://github.com/cloudflare/skills),
[Diagram Design](https://github.com/cathrynlavery/diagram-design),
[junr03/skills](https://github.com/junr03/skills),
[mattpocock/skills](https://github.com/mattpocock/skills), and
[Philosopher](https://github.com/frypan05/philosopher-OKF). Gallatin's Codex
configuration package does not bundle skills:

```nix
{
  imports = [ ../shared/skills ];
  gallatin.skills.enable = true;
}
```

List any number of named skill repositories in `repositories.nix`. Each entry
has its own pinned `source` and optional `directories`. The installer combines
skills from all entries. Pin each external source to a Git revision.
The installer searches `.agents/skills/` and `skills/` by default. Set
`directories` on a repository to choose other roots.

Each directory containing `SKILL.md` becomes one link named after that directory.
Discovery stops at the manifest, so supporting files and subdirectories stay with
the skill. When a search root itself contains `SKILL.md`, its link uses the
repository name. Missing roots are skipped. Duplicate link names fail evaluation.

The module manages individual skill links. Home Manager's normal collision
checks apply to existing files.

Run the discovery and pinned-source checks from the repository root:

```sh
nix build --no-link .#checks.$(nix eval --impure --raw --expr builtins.currentSystem).shared-skills
```

Set `gallatin.skills.repositories` for additional repository sources and
`gallatin.skills.individual.<name>` to a directory containing `SKILL.md` for
individual skills. Individual names must be safe path components. All sources
share one destination namespace, and collisions fail evaluation.
