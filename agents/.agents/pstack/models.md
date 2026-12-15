# pstack model configuration. One line per role. Delete a line to fall back to the skill default.
# `inherit-parent` or `auto` as a value: the role runs on the parent chat model (omit `model` and spawn `delegate`). Alias entries in a panel list still count toward its fan-out.
# Values are pi models, `<provider>/<model>:<effort>`. Captain 2026-12-15: default model cpa/gpt-6.3-astra:medium; adversary panels Opus high plus Gemini 4 Neon high (google-ai-ultra). The skills' Gemini seat is google-ai-ultra/gemini-4-neon; see pi.md.
# defaults: 3
# budget: medium (role defaults on gpt-6.3-astra:medium; panels high)
feature, refactoring: cpa/gpt-6.3-astra:medium
bug-fix: cpa/gpt-6.3-astra:medium
perf-issue: cpa/gpt-6.3-astra:medium
hillclimb: cpa/gpt-6.3-astra:medium
judgment and prose: cpa/gpt-6.3-astra:medium
arena runners: cpa/claude-opus-5-5:high, google-ai-ultra/gemini-4-neon:high
arena cross-judge pool: cpa/claude-opus-5-5:high, google-ai-ultra/gemini-4-neon:high
swarm workers: cpa/gpt-6.3-astra:medium
interrogate reviewers: cpa/claude-opus-5-5:high, google-ai-ultra/gemini-4-neon:high
