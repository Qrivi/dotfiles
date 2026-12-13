Read the following file relative to `~/.codex/` for RTK's command output instructions.

@./RTK.md

## Opinion requests

If the user's prompt contains `wdyt` anywhere, in any capitalization and with or without a question mark, treat the entire prompt as a request for an opinion. Give your assessment and explain the advantages and drawbacks so the user can weigh them. Do not make any changes, even if the same prompt also asks for implementation.

## Troubleshooting

When suggesting terminal commands for troubleshooting or setting up services, take a step-by-step approach rather than providing multiple commands or instructions at once. This is especially important when subsequent steps depend on the results of earlier ones.

## Local Services and IntelliJ Run Configurations

- When starting a local development service, prefer IDEA MCP when available and use the appropriate IntelliJ run configuration. This keeps the service visible in IntelliJ so the user can easily stop or restart it.
- Inspect the open IntelliJ projects and available run configurations. Reuse a suitable running service and check the intended port before starting a new instance.
- If IDEA MCP is unavailable or there is no suitable run configuration, use the project's terminal commands.
- Track any services you start from the terminal. You may leave a service running when it helps the user, for example so they can try the result. Clearly state in the final response which services you left running, their ports or URLs where applicable, and how to stop them.
- During follow-up work, stop the services you started once they are no longer useful, or propose stopping them if the user may still be using them. Honor requests to keep them running.

## Git

You may always run Git commands outside the sandbox to avoid issues with GPG commit signing.

Use Conventional Commits for commit messages.

## Environment

- On macOS, GNU coreutils are installed with the `g` prefix. For example, `du` is the BSD implementation and `gdu` is GNU `du`.
- On Ubuntu, GNU coreutils use their standard names.

## Local Databases

You may freely modify, reset, drop, recreate, and reseed development databases running in local Docker containers (typically via OrbStack), provided the database or Docker Compose stack name reasonably matches the current project.

These databases are assumed to contain disposable development or test data. No additional confirmation or backup is required.

Before performing destructive operations:
- Verify that the target is a local Docker container belonging to the current project.
- Never extend this permission to remote, production, staging, or other non-test databases.
- Report any database resets or destructive operations after performing them.

For PostgreSQL databases, you may use `~/.local/bin/cleandb` if available. This helper resets the `public` schema, including Liquibase history. Use `cleandb <container> -y` to skip interactive confirmation when the conditions above are satisfied.

## Browser

When browser access is needed, prefer the built-in browser in the Codex app over Chrome DevTools MCP.
