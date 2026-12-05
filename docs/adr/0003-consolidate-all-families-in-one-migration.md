# Consolidate all families and upgrade dependencies in one migration

Implement the full consolidation of Blacktail, Electricpeak, and Hyalite into Gallatin together, including all managed dependency upgrades. The user chose a complete migration instead of a preliminary shared-feature demonstration, staged family migration, or temporary compatibility entry points. Implementation can use one public/private PR pair or a stack of PRs.

This avoided maintaining a transitional architecture but combined relocation and upgrade risk. Public syntax, regression, example-build, and publication-boundary checks remain required. Attempt exact-pair trusted integration and report production failures or missing coverage without treating them as universal merge blockers. Application data recovery is separate from configuration rollback.
