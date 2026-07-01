# Claude Code status line

Custom status line for Claude Code, rendered by [`statusline-command.sh`](./statusline-command
.sh).

Claude Code runs the script on every status refresh, passing a JSON blob on **stdin**.
The script prints a single formatted line to **stdout**, which Claude Code shows at the
bottom of the terminal.

## Example output

```
st-health | learn [main*] | ctx:25% | Opus 4.8 (1M context) | xhigh | 5h 12% 7d 3%
```

## Wiring

Enabled via `~/.claude/settings.json`:

```json
"statusLine": {
  "type": "command",
  "command": "~/.claude/statusline-command.sh"
}
```

## Requirements

- `bash`
- [`jq`](https://jqlang.github.io/jq/) — parses the JSON on stdin
- `git` — optional; used only to show the branch when the current dir is a repo
- `hostname` — optional; falls back to empty if missing

## Segments

Left to right, each segment appears only when its data is present:

| Segment | Source (stdin JSON) | Example | Color |
| --- | --- | --- | --- |
| Host | `hostname` (domain stripped) | `st-health` | cyan |
| Project | `workspace.current_dir` (basename) | `learn` | default |
| Git branch | `git` in `current_dir`; `*` = dirty, `detached` = no branch | `[main*]` | blue 
|
| Context used | `context_window.used_percentage` | `ctx:25%` | default |
| Model | `model.display_name` (`Claude ` prefix + trailing date stripped) | `Opus 4.8 (1M con
text)` | yellow |
| Reasoning effort | `effort.level` | `xhigh` | magenta |
| Rate limits | `rate_limits.five_hour` / `seven_day` `.used_percentage` | `5h 12% 7d 3%` | gr
een |

Segments backed by optional fields are hidden when the value is `null`/absent — e.g. the
context segment disappears until Claude Code first reports a percentage, and the rate-limit
segment is absent on API billing.

## Design note: field separator (do not use tabs)

The script extracts all fields in one `jq` call, then splits them with `read`. The join/split
separator is **ASCII Unit Separator `0x1F`** (`join("\u001f")` in jq, `IFS=$'\x1f'` in bash) —
**not** a tab.

This is deliberate. Tab is an *IFS-whitespace* character, so `IFS=$'\t' read` collapses runs o
f
tabs and treats an **empty field as no delimiter**. When an optional field like
`context_window.used_percentage` is `null` (→ empty), every later field shifts one slot left —
so the effort level (`xhigh`) would land in the context slot and render as a bogus `ctx:xhigh%
`.

`0x1F` is non-whitespace, so empty fields are preserved and each value stays in its own slot.
Keep the separator a non-whitespace character if you edit the field list.

## Customizing

- **Add/remove a field:** edit the `jq` array (keep the order in sync with the `read`
  variable list), then render it in the `echo -e` at the bottom.
- **Colors:** the ANSI variables (`cyan`, `yellow`, …) are defined near the top.
- **Model shortening:** the `sed` on the `display_name` strips a leading `Claude ` and a
  trailing 8-digit date; adjust if you want the full name.

## Testing

Pipe a sample payload straight into the script:

```bash
echo '{
  "workspace": {"current_dir": "/data/python/learn"},
  "model": {"display_name": "Opus 4.8 (1M context)", "id": "claude-opus-4-8[1m]"},
  "context_window": {"used_percentage": 25},
  "effort": {"level": "xhigh"},
  "rate_limits": {"five_hour": {"used_percentage": 12.4}, "seven_day": {"used_percentage": 3.1
}}
}' | ~/.claude/statusline-command.sh
```

Test the edge case that caused the old `ctx:xhigh%` bug by setting
`"context_window": {"used_percentage": null}` — the context segment should simply be omitted,
and effort should still render correctly as its own segment.
