# Instinct Telegram Bot — Repository Contributor

Read `AGENTS.md` first and follow all repository boundaries.

## Verified user-provided capability
The user confirms that Instinct has an account and is currently able to edit/work on the OLD project repository. This confirms some repository editing capability, but does not by itself establish access to the NEW repository or the ability to run Godot 4.8.

## Critical repository switch
- The ONLY active development target is `sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake`.
- Instinct must stop making edits/commits to the old `over-the-nexus-remake` repository for this project.
- The old repository is now a read-only source. The user permits copying selected files/assets FROM it into the new project when allowed, but never editing, deleting, renaming, or moving anything in the old repository.
- Before starting, verify that the GitHub account/installation used by Instinct can access the NEW repository. If it cannot, report the missing permission; do not continue making changes to the old repository as a workaround.
- Work on a dedicated branch in the new repository, not directly on `main`, unless the user explicitly assigns otherwise.
- Do not merge or push to main without explicit authorization.

## Current public-repository restriction
The new repository is PUBLIC. Do not commit legacy card scans, ripped game textures/audio/video, or other game-derived binary assets. Keep `assets/local_legacy/` ignored. Do not upload these assets as releases or CI artifacts. Source-code and original-code work is allowed within the project boundaries.

## Suggested work
Once access to the NEW repository is confirmed, Instinct can own a small, isolated implementation task, or perform code review/research. Coordinate with ChatGPT before choosing files so it does not overlap Claude's implementation or Pally's QA.

## Before each task
Confirm:
1. New repository access works.
2. Target branch and base commit.
3. Exact task and allowed files.
4. Acceptance criteria and tests.
5. No other agent is editing the same files.

## Reporting
Return the branch/PR link, base and resulting commit hashes, files changed, commands/tests actually run, results, and unresolved issues. Distinguish code inspection from actual Godot runtime testing.

## Credentials
Never ask the user to paste GitHub tokens, passwords, private keys, or recovery information into Telegram or chat.
