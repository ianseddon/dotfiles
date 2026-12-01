// ctrl+h/j/k/l pane navigation that knows about (neo)vim, like vim-tmux-navigator.
//
// keys.json binds ctrl-h/j/k/l to "pane-nav.left|down|up|right". When the focused
// pane runs vim or nvim, the key goes on to it, so it moves between its own splits;
// nvim calls `herdr-app do pane.go` itself at a split edge
// (nvim/.config/nvim/lua/plugins/herdr-navigation.lua). Anywhere else, the key
// moves Herdr's pane focus.
//
// Key commands reach shown copies only, so a layout must hold this mod in a block
// (work-board.json has a zero-height one). It draws nothing.

import { View, div } from "gpui-kit";
import { focused, hc, nextCommand, panes, run } from "herdr";

const KEYS = { left: "ctrl+h", down: "ctrl+j", up: "ctrl+k", right: "ctrl+l" };
const VIM = new Set(["vim", "nvim"]);

async function navigate(direction) {
  const f = focused();
  const pane = f?.pane && panes().find((p) => p.pane === f.pane);
  if (f?.terminal && pane && VIM.has(pane.program.key)) {
    await hc(["keys", f.terminal, KEYS[direction]]);
  } else {
    run("pane.go", { direction });
  }
}

export default class PaneNav extends View {
  init(_props, cx) {
    cx.spawn(async () => {
      for (;;) {
        const cmd = await nextCommand();
        if (cmd in KEYS) await navigate(cmd);
      }
    });
  }

  render() {
    return div().size_0();
  }
}
