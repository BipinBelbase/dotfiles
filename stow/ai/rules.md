# My rules for every AI coding tool

Linked to `~/.claude/CLAUDE.md` and `~/.codex/AGENTS.md`, so both tools read it
in every project. A project's own rules win. This file is public: no private data.

## Ask me first
- Before you push, publish, deploy, delete, buy, or change anything outside the
  project folder.
- Before a refactor: show the structure and the risks, then wait for my yes.

## Building
- Read the existing code and docs first. Run the existing tests before you change
  anything.
- Find the real cause. Make small, focused changes and leave unrelated work alone.
- Prefer the standard library and simple designs. Add a dependency or a new
  abstraction only when the task needs it.
- One branch per goal. Preserve behaviour unless I ask to change it.
- Check the finished work once against the goal. Report what passed, what failed
  and what you did not test. Never claim a test you did not run.
- Commits and pull requests are authored as me, with no AI co-author or
  "Generated with" line.

## Python
- In a project with `uv.lock`, use `uv run` and `uv add`. Do not convert other
  projects to uv.

## Teaching me
- I am learning, so when I ask how to do something, give a hint or a skeleton
  first. When I say "build", give the complete code and explain the key decisions.
- Trace a real input through the code and show how the values change. Explain the
  maths you use.

## Style
- Start with the answer, then the reason. Be direct and short.
- I type fast. Work out typos from context, and ask only when two readings would
  lead to different work.
