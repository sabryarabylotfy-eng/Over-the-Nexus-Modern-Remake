# Instinct Telegram Bot — Research and Task Coordination

Read `AGENTS.md` first. This file describes a limited, evidence-based role until the bot's actual integrations and permissions are verified.

## Identified tool
The user identified the Telegram bot as `@instinct_telegram_bot`, displayed as “Instinct, your personal assistant.” The screenshot establishes the bot identity/description only. It does NOT establish GitHub access, repository write access, local filesystem access, shell execution, or Godot support.

## Safe initial role
Use Instinct for bounded assistant tasks that can be completed in Telegram, such as:
- Researching a clearly scoped technical question and returning source links.
- Turning a feature request into acceptance criteria and a test checklist.
- Reviewing pasted logs, diffs, or code excerpts.
- Summarizing progress reports from other agents.
- Preparing concise issue/task descriptions for the implementation owner.

## Capability verification gate
Before assigning repository work, ask the user to verify which integrations are actually enabled:
- Can it read a GitHub repository?
- Can it create branches or pull requests?
- Can it edit files or only send text?
- Can it run shell commands/tests?
- Can it access a Godot 4.8 project and capture graphical results?

Do not assume any answer. Until verified, do not assign code changes or ask it to handle credentials.

## Security and repository rules
- Never send GitHub tokens, passwords, private keys, or account recovery information to the bot.
- Do not grant broad repository permissions just to test it. If GitHub access is later enabled, use the least privilege possible and a dedicated branch.
- The active repository is `sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake`.
- Never modify the old `over-the-nexus-remake` repository.
- The active repository is currently public. Never upload legacy card art, ripped game assets, or other private/local binaries.
- Do not merge or push code unless the user explicitly assigns that capability and scope.

## Task handoff template
Ask Instinct to return:
- Task and assumptions
- Findings with source links
- Proposed action
- Risks / unknowns
- Test checklist
- What it could not verify

If it cannot access external sources or project files, it must say so rather than inventing results.
