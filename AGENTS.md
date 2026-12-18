# Gallatin

## Service isolation

A missing or invalid secret, configuration file, or other dependency must only
affect services that require it. Unrelated services must keep running and be
able to start or restart during boot and configuration switches.

Validate service-specific inputs when the consuming service starts. Keep them
out of shared checks that could block unrelated services. If an input is
unavailable, skip or safely stop the affected service and report the problem
without logging secret values.

When changing service dependencies, test the missing-input case and verify
that unrelated services remain available.
