// Local patch (Ian's dotfiles): workflows kept in the dotfiles. store.js adds
// each one to prs-state.json once, by id. After that it is ordinary state: turn
// it off or edit it on the Workflows page, and a deleted one stays deleted.
// Give a changed definition a new id so it is seeded again.
export const BUILTIN_WORKFLOWS = [
  {
    id: "builtin-resolve-conflicts",
    name: "Resolve conflicts on my PRs with Sonnet",
    enabled: true,
    triggers: ["became_conflicting"],
    conditions: { repos: [], draft: "any", mineOnly: true },
    actions: [{ kind: "resolve_conflicts", value: "" }],
  },
];
