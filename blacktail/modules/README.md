# Blacktail modules

The family composes profile-specific packages, Homebrew selections, Home
Manager settings, and the shared Gallatin modules. `personal`, `work`, and
`runner` selections are defined through the private profile input; `runner`
inherits `personal` unless explicitly supplied. Local host identities, keys,
DNS records, and runner service settings belong in the sensitive repository.
Passwords and private keys remain in their existing secret stores.

`blacktail.skills.repositories` adds materialized skill repositories and
`blacktail.skills.individual` adds individual skill directories. Duplicate
destinations are rejected. Shared skills are enabled through the common
`gallatin.skills` module.
