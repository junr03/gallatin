# Electricpeak

Electricpeak manages a NixOS server and its Home Manager user. Its public source
was imported from `eefab01eb848383e84c3a84460c3496d8571b425`.

The family entrypoint takes root flake inputs and returns named outputs, including
`nixosConfigurations.electricpeak-public` with synthetic settings and, when the
private contract is present, the production `electricpeak` configuration. See
[assembly](../docs/assembly.md) for its required private files and exact-pair
validation. Public examples remain available with private sources present.

Add family package selections and unfree declarations in `modules/packages.nix`,
service configuration under `modules/`, and reusable behavior under `shared/`.
Keep identities, host settings and credentials private. Electricpeak shares the Rex
snapshot channel with Hyalite and retains its OpNix compatibility patch. See
[source revisions](../docs/source-revisions.md). Use the root
[commands](../docs/commands.md), [operations guide](../docs/operations.md), and
[conventions](../docs/conventions.md) for testing and activation.

## Morning brief

Home Manager installs `morning-brief.timer` for the personal user. It runs
at 7 AM Pacific on weekdays. Missed runs are skipped. The user manager
continues running after logout through lingering.

Before activation, check for duplicate schedules and confirm that Codex
can read the aiOS Bootstrap page, calendars and Daily Notes through the
user's connections. The workflow in Notion defines the briefing and its
write permissions. The read-only filesystem sandbox does not restrict
remote writes to a particular Notion page.

After activation, check `systemctl --user list-timers morning-brief.timer`
and verify the first delivery in Daily Notes. Check the last run with
`systemctl --user show morning-brief.service -p Result -p ExecMainStatus -p ExecMainExitTimestamp`.
The runner discards transcripts and fails unless Codex reports verified
delivery. To pause until the next activation or restart, run
`systemctl --user stop morning-brief.timer`. Starting the service manually
can create or update today's note.

## Project tracking

`project-tracking.timer` runs at 8 AM Pacific on weekdays, one hour after
the morning brief. It uses the same runner and skips missed runs. Before
activation, verify that exactly one active project instruction in aiOS
contains the heading `Scheduled project tracking`, the project authorizes
the schedule, and the user can read Jira issues and history.

The tracker can update existing Notion pages. It cannot create a missing
Daily Note through its configured Notion tools. Jira read-only access and
destination restrictions depend on the agent following the instructions.
Check `systemctl --user list-timers project-tracking.timer` and
`systemctl --user show project-tracking.service -p Result -p ExecMainExitTimestamp`.
A successful run may leave no entry when the workflow calls for silence.

## Weekly family look ahead

`family-look-ahead.timer` runs Sundays at 5 PM Pacific. The Friends & Family
operating guide in aiOS defines the review. Check Sunday's Daily Note for
the single Family look ahead section before Notes. No notification is sent.

Check the schedule with `systemctl --user list-timers family-look-ahead.timer`
and the last run with `systemctl --user show family-look-ahead.service -p Result -p ExecMainExitTimestamp`.
As with the morning brief, the agent enforces the destination and calendar
restrictions. Missed runs are skipped.

## Container operations

Run `electricpeak-containers` in an Electricpeak SSH session. In LazyDocker,
press `b` in the Containers panel and choose **Open systemd units**. Use `isd`
to search for the exact unit, such as `docker-grafana.service`, and press
`Ctrl+O` for lifecycle actions. Installed units are visible even when their
containers have been removed. Network and volume helpers appear in `isd` too.

For a visible container, press `c` for unit status, journal, stop, restart, or
**Pull configured image and restart**. The pull action uses the configured
image reference and restarts the unit only if it is still active after a
successful pull. For a digest pin, update the Compose source and deploy it.
Use the systemd actions for managed services. LazyDocker's built-in Docker
actions bypass the units and their dependencies.
