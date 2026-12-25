# I A

`I` and `A` go into Insert mode at the edges of the line, wherever the cursor
is on it. `I` inserts before the first character that is not a space, so the
indent stays as it was. `A` appends after the last character. Each does a move
and an `i` or `a` in one key.

| Key | What it does |
| --- | --- |
| `I` | Insert before the first non-blank character of the line |
| `A` | Append after the end of the line |

## Example

The cursor, shown as `[ ]`, is in the middle of a line that needs a comma:

```text
    "med[i]um"
```

Type `A`, then `,`, then `Esc`:

```text
    "medium"[,]
```

`I` works the same way at the other end. Anywhere on `    def load(self):`,
typing `I`, `async `, and `Esc` makes it `    async def load(self):`, with the
indent as it was.

## When to use it

Whenever the text goes at the start or the end of a line: a keyword in front,
a missing comma or bracket, a comment. There is no need to move there first.

## The trap

Moving to the end with `$` and then pressing `a`, or to the start with `0` and
pressing `i`. It takes a key more, and `0` lands before the indent, so the
text goes in the wrong place on an indented line. `.` also repeats `A` as an
append at the end of whichever line you are on, which `$a` does not.

```json
{
  "id": "insert-line",
  "title": "I A",
  "keys": [["I", "insert at the start of the line, after the indent"], ["A", "append at the end of the line"]],
  "snippets": ["python"],
  "generators": [
    {
      "at": "^\\s*\\zsdef \\a.*",
      "keys": "Iasync <Esc>",
      "goal": "Make the highlighted function async: put \"async \" in front of it."
    },
    {
      "at": "^\\s*\\zs\\w\\+\\.\\%(append\\)\\@!\\w\\+(.*)$",
      "keys": "Iresult = <Esc>",
      "goal": "Keep what the highlighted call returns: put \"result = \" in front of it."
    },
    {
      "at": "^\\s*\\zs\\%(return \\S\\|\\w\\+ = \\l\\w*(\\)[^#]*)$",
      "keys": "A or None<Esc>",
      "goal": "Give the highlighted line a fallback: add \" or None\" at its end."
    },
    {
      "at": "^\\s\\+\\zs\\w\\+: \\w\\+$",
      "keys": "A | None<Esc>",
      "goal": "Let the highlighted field be None too: add \" | None\" at its end."
    },
    {
      "at": "^import \\w\\+$",
      "keys": "A, {module}<Esc>",
      "vars": {"module": ["os", "re", "time", "math"]},
      "goal": "Import {module} on the highlighted line too: add \", {module}\" at its end."
    },
    {
      "at": "^\\s*\\zs[^# ].*",
      "keys": "I# <Esc>",
      "goal": "Comment out the highlighted line with \"# \"."
    },
    {
      "at": "^\\s*\\zs[^# ][^#]*$",
      "keys": "A  # {note}<Esc>",
      "vars": {"note": ["TODO", "see #142", "keep in sync", "temporary", "slow", "checked"]},
      "goal": "Add the comment \"# {note}\" at the end of the highlighted line, after two spaces."
    }
  ],
  "scenarios": [
    {"id": "missing-comma", "ft": "python", "start": "{at}",
     "vars": {"item": [{"at": "edium", "word": "medium", "a": "small", "b": "large"},
                       {"at": "aging", "word": "staging", "a": "dev", "b": "production"},
                       {"at": "eekly", "word": "weekly", "a": "daily", "b": "monthly"}]},
     "lines": ["CHOICES = [", "    \"{a}\",", "    \"{word}\"", "    \"{b}\",", "]"],
     "goal": "Add the comma missing after \"{word}\".",
     "solution": "A,<Esc>"},
    {"id": "await-call", "ft": "python", "start": "{at}(",
     "vars": {"call": [{"at": "ave", "fn": "save", "arg": "order"}, {"at": "end", "fn": "send", "arg": "receipt"},
                       {"at": "ublish", "fn": "publish", "arg": "event"}]},
     "lines": ["async def finish({arg}):", "    if {arg}.ready:", "        {fn}({arg})", "    return {arg}"],
     "goal": "Await the call: put \"await \" in front of {fn}({arg}).",
     "solution": "Iawait <Esc>"},
    {"id": "end-sentence", "ft": "markdown", "start": "{at}",
     "vars": {"step": [{"at": "igrations", "line": "Run the migrations"}, {"at": "orkers", "line": "Restart the workers"},
                       {"at": "ashboard", "line": "Watch the dashboard"}]},
     "lines": ["## Release", "", "- Tag the commit.", "- {line}", "- Tell the team."],
     "goal": "End \"{line}\" with a period, like the items around it.",
     "solution": "A.<Esc>"}
  ]
}
```
