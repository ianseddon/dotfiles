// The Overview's worktrees: a row per checkout, and the form for a new one.
// Patched in the dotfiles (see UPSTREAM.md): the form checks the PR out with
// worktrunk, so it has no branch or folder fields.
import { div } from "gpui-kit";
import { v_flex, h_flex } from "gpui-base";
import { run, theme } from "herdr";
import { TEXT, Button, Row, TextButton } from "./ui.js";

export const worktreeViewMethods = {
  worktreeRows(body) {
    const list = this.currentWorktrees();
    const form = this.worktreeForm;
    const formOpen = form && form.pr.id === this.pr?.id && form.repo === this.pr?.repository;
    // worktrunk keeps one checkout per branch: once the PR's is listed, its row opens it.
    const action = formOpen || list.some((w) => w.branch === this.pr?.headRefName)
      ? null
      : TextButton({
          id: "pr-create-worktree",
          icon: "checkout",
          label: "New worktree",
          onClick: (cx) => this.showWorktree(cx),
        });
    const info = { key: "worktrees", label: "Worktrees", count: list.length, action };
    this.group(body, info, (into) => this.worktreeList(into, list, formOpen ? form : null));
  },

  worktreeList(body, list, form) {
    const t = theme();
    list.forEach((worktree, i) => {
      const space = this.worktreeSpace(worktree);
      body.child(
        Row({
          id: `pr-worktree-row-${i}`,
          onClick: (cx) => {
            if (space) run("space.select", { id: space.id });
            else
              run("space.new", {
                folder: worktree.path,
                machine: this.sp?.machine ?? "",
                tab: worktree.name,
              });
            cx.notify();
          },
        })
          .tooltip(space ? `Switch to ${worktree.path}` : `Open ${worktree.path} as a space`)
          .child(div().flex_none().child(worktree.name))
          .child(
            div()
              .flex_1()
              .min_w(0)
              .truncate()
              .text_right()
              .text_size(TEXT.small)
              .text_color(t.dim)
              .child(worktree.branch),
          ),
      );
    });
    if (form) body.child(this.worktreeFormView(form));
  },

  worktreeFormView(form) {
    const t = theme();
    const close = (cx) => {
      this.worktreeForm = null;
      cx.notify();
    };
    const choices = this.launchChoices(form);
    const current = choices.find((c) => c.key === form.launch) ?? choices[0];
    const box = v_flex()
      .id("pr-worktree-form")
      .flex_none()
      .mx(8)
      .my(4)
      .p(10)
      .gap(8)
      .rounded(8)
      .border_1()
      .border_color(t.border)
      .bg(t.raised);
    box.child(
      div()
        .text_size(TEXT.caption)
        .text_color(t.dim)
        .whitespace_normal()
        .child(
          `Checks out ${form.pr.headRefName} with worktrunk on ${form.sp.machine ?? "this computer"}, as a new space.`,
        ),
    );
    const actions = h_flex()
      .gap(8)
      .items_center()
      .justify_end()
      .flex_wrap()
      .child(
        this.chooser({
          id: "pr-worktree-launch",
          prefix: "Open with",
          label: current.name,
          accessibilityLabel: "Open the worktree with",
          width: 200,
          choices: choices.map((c) => ({ id: c.key, label: c.name })),
          value: form.launch,
          onChoose: (key) => {
            form.launch = key;
          },
        }),
      )
      .child(Button({ id: "pr-worktree-cancel", label: "Cancel", onClick: close }))
      .child(
        Button({
          id: "pr-worktree-submit",
          label: "Check out",
          primary: true,
          onClick: (cx) => this.createWorktree(cx),
        }),
      );
    return box.child(actions);
  },
};
