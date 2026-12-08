# pstack model configuration. One line per role. Delete a line to fall back to the skill default.
# `inherit-parent` or `auto` as a value: the role runs on the parent chat model (omit `model` and spawn `delegate`). Alias entries in a panel list still count toward its fan-out.
# Values are pi models, `<provider>/<model>:<effort>`. The skills' Gemini seat is opencode/gpt-6.2-sol; see pi.md.
# defaults: 3
# budget: large (xhigh)
feature, refactoring: cpa/claude-opus-5-5:xhigh
bug-fix: cpa/claude-opus-5-5:xhigh
perf-issue: cpa/claude-opus-5-5:xhigh
hillclimb: cpa/claude-opus-5-5:xhigh
judgment and prose: cpa/claude-opus-5-5:xhigh
arena runners: cpa/claude-fable-5-2:high, cpa/claude-opus-5-5:high, opencode/gpt-6.2-sol:xhigh
arena cross-judge pool: cpa/claude-opus-5-5:high, opencode/gpt-6.2-sol:xhigh
swarm workers: cpa/claude-opus-5-5:high
interrogate reviewers: cpa/claude-fable-5-2:high, cpa/claude-opus-5-5:high, opencode/gpt-6.2-sol:xhigh
