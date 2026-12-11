# Stage 4: Implement

Input: `design_review: ok` (feature/refactor) or `decisions:` (bug).

**Feature / refactor — one subagent per plan task, in this session:**

1. Journal `implement | start, <n> tasks | agent`.
2. Take the first `### Task N:` that still has a `- [ ]`. Journal `implement | task N started`.
   One foreground subagent with: the plan path, the task name, the worktree, the repo's test and
   commit rules. It works autonomously (no questions), does only that task's items, ticks its
   boxes, makes ONE commit, never pushes, and reports `done` plus any `[decision]` or
   `[deviation]` lines.
3. Check: tree clean, the last commit is the task's and ticks its boxes. Its decisions go to
   Facts `impl_decisions:`. One line in chat: "task N of M done, <sha>".
4. A failure, a dirty tree or open boxes → stop the loop, name the cause, fix or rerun once with
   the cause in the prompt. Never a third try silently.
5. All boxes ticked → Facts `implemented: <HEAD sha>`, tell the human only the decisions that
   change behaviour, an API or data.

**Bug — in this session:** reproduce first, then NAME the root cause in chat (expected, actual,
where, why) before changing anything. Facts `repro:`, `root_cause:`; Journal
`repro | <cause> | agent`. Write the failing test, fix, Journal `fix | <what>, test green | agent`.
Cannot reproduce → say so and stop; never code against a guess.

Human: none. Next: stage 5.
