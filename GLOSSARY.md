# Gallatin configuration

Gallatin describes shared configuration and the configuration families used across personal machines.

## Language

**Configuration family**:
A group of machine configurations with a common operating environment and management scope. Blacktail covers macOS clients, Electricpeak covers the NixOS home server, and Hyalite covers a lighter Nix-managed environment on Ubuntu.

**Profile**:
A selection of configuration expressing a machine's intended use within a configuration family.

**Host**:
An individual machine that uses a configuration family and a profile.

**Shared configuration**:
Reusable configuration that can be consumed by appropriate families or profiles. Shared configuration may be specific to an operating environment; it need not apply to every machine.

**Sensitive configuration**:
Configuration that must remain private and is maintained separately from public configuration.
