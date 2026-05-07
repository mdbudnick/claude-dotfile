#!/usr/bin/env node
// UserPromptSubmit hook — inject standing reminders as additional context.
// stdout from this hook is appended to the model's context for the turn.

const reminders = `<standing_reminders>
- Use all available skills (Skill tool), installed plugins (slash commands, agents, hooks), and MCP servers when they apply to the task. Check the skills list, plugin commands, and MCP tool inventory before defaulting to manual work.
- Make sure you are using Serena tools and the Ruflo plugins/agents, and even the swarm, for taking care of complex code tasks
- Ask clarifying questions when the request is ambiguous, scope is unclear, or assumptions would materially change the implementation. A 30-second question beats a wrong turn.
- Organize work into logical, discrete, revertable git commits. One concern per commit. Each commit should build and pass tests in isolation so any single commit can be reverted without breaking the tree.
</standing_reminders>`;

process.stdout.write(reminders);
