# Consolidate configuration in Gallatin with a separate private repository

Consolidate the public configuration from Gallatin, Blacktail, Electricpeak, and Hyalite into Gallatin, with a shared layer and Blacktail, Electricpeak, and Hyalite configuration trees. Changes currently require coordinated pull requests and repeated promotion of reusable code between repositories; one repository allows a shared change and its consumers to be reviewed together under consistent conventions. Shared modules may target specific operating environments.

Keep sensitive configuration in a separate private `gallatin-sensitive` repository with a shared layer and corresponding family subdivisions. This preserves the public/private boundary at the cost of coordinated public and private changes when both are affected. Gallatin records one exact private revision; a common assembly command checks it out for authorized local builds and trusted CI instead of using submodules. Public checks run without private access. Trusted integration validates both candidate commits before either merges; private merges first, then the public pin is updated and integration reruns against the final pair before public merges. Private merges alone do not activate machines.

The consolidation preserves intended machine roles and selections while consolidating structure and conventions and upgrading dependencies. Broader behavior changes require explicit decisions. Host activation remains manual.

Preserve Gallatin's history and import reviewed snapshots of the other repositories, recording their source commits. Keep the original repositories as historical references. Hyalite's history is not imported into public Gallatin.
