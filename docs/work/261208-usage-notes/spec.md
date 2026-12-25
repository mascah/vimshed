# Clearer goals, shorter routes and spaced review

Status: all three slices implemented on 2026-12-25 against `main` at
`8aaefad`, with `just check` passing and no terminal check skipped. The week's
trial under After implementation is still to do. This spec replaces the
[December 8 draft](december-08.md), which
preserves the original feedback and earlier decisions. Use this file for
implementation, including where the two disagree.

## Problem

A learner sometimes has to guess what to do, can miss a shorter way to do
it even after succeeding, and can earn a month away from a lesson in an hour.
Coming back after a break should also leave room to learn something new.

The December 25 review sampled generated goals in stock Vim 9.2. The
counts below measure what the runner offered in those samples.

- 16 of 300 `h j k l` goals pointed to empty lines. In separate terminal
  runs, 58 of 88 empty paragraph targets at 80×24 and 17 of 65 at 80×40
  started outside the practice window. A sign alone cannot guide that jump.
- All 150 generated edits sampled in each of `x r`, `s` and `i a` began
  on their one-character target. A block cursor can cover the highlight.
- Even after excluding the 43 goals reachable by `0`, `^` or `$` in a
  sample of 300 `W B E` goals, 144 of the remaining 257 could earn a clean
  grade by repeating the corresponding lowercase motion. Today a clean
  result conceals the lesson's solution.
- The scheduler promotes every pass. Simply changing replay to ignore early
  reviews would also move some existing learners back through the boxes.

## Intended behavior

### 1. Make the destination clear before the first key

A learner can identify the destination or edit from the prompt and visible
marks. Finding a definition or a search result can itself be the exercise.
Keep those clues intact.

**Cursor goals.** Keep the normal highlight when it identifies the target.
For a generated goal that relies on the highlight and starts with the target
out of view, describe the destination in the panel. Keep the mark so it
appears when the learner reaches that part of the buffer. Describe the
result, without revealing the solution keys or forcing a particular route.

- In [cli.go](../../../_snippets/cli.go), from line 16 to line 2, say
  “Move to the second blank line above.” Line 9 is the first. The goal
  works even with only twelve lines visible in the practice window.
- For a jump to the beginning of the file, say “Move to the first
  nonblank character of the first line” when that is the actual target.
  For a longer vertical move, a cue such as “Move 8 lines down to the
  first character of `return`” identifies both the line and the column.
  Disambiguate repeated text. Use an exact position if a short description
  would be ambiguous. Count buffer lines independently of wrapping.
- Base the cue on the starting position and the target Vim actually
  produced. Keep it stable through intermediate moves. Do not assume
  every paragraph motion reaches a separator or every scroll travels eight
  lines. Existing accurate prompts such as “Jump to line 12” can stand.
- Only the paragraph lesson draws generated cursor goals on empty lines.
  Mark the empty line in the gutter without inserting text. Say “Move to
  the marked blank line” when visible. For a distant separator, describe
  which blank line and in which direction. Clear the sign when the goal
  changes or ends. A line containing spaces is distinct from an empty line.

**Edits and competing highlights.** Keep the current starting point.
When the entire edit site is one character under the cursor, name it
directly, for example “Delete the character under the cursor.” Keep clear
prompts like “Pass ctx inside the empty parentheses.” In shell-launched
rounds, turn off stock matchparen highlighting so brackets do not compete
with the target. Leave other Vim sessions alone.

Respect `g:vimshed_highlight = 0` for signs and highlights alike. Give a
location cue for a generated cursor goal that would otherwise depend on a
missing mark. Keep `:ShedCheck` consistent with the prompt. Document the default
`ShedTarget` link to `DiffText` and a vimrc example in the README.

### 2. Teach a shorter route while the edit is fresh

The cursor starts on the `u` of `user` in `return user.name || fallback`. The target
is the first `|`. Vim reaches it with `W`, `3w` or `www`. When par is
`W`, the next goal opens as usual and the existing result line reads

```text
Last: 3 keys · par 1 · clean · shorter: W
```

- On a clean built-in goal above par, append the existing par solution
  in the runner's usual key notation. This is one known shorter route.
  No shortest-path search or inference about the learner's technique.
- At or below par, keep the current clean result. Hinted, skipped and
  over-margin attempts keep their current feedback. Preserve custom drills'
  current behavior, including drills without par.
- Apply the same rule in learn, review, section and mixed rounds. The
  last goal uses the existing Last line in the summary. Add no new list
  to the summary and no pause. If space is tight, omit the extra
  suggestion before hiding the new goal or showing half a key sequence.

**Lesson changes.** Give `I A` realistic non-comment edits at both ends
of a line. For example, prefix an indented Python definition with `async `
or append punctuation to a list item that needs it. Keep commenting as
one use of each key. Show at least one non-comment edit on the page too.
Use suitable text for each edit. A round should make the purpose of the
two keys clear even when the learner skips the page.

The `d` page explains that `D` is short for `d$` and points to `dd cc D C`.
The `s` page distinguishes the Ex command `:s`. The `y p P` example
duplicates a line with `yyp`. Keep `ddp` in “When to use it” and in its
swap scenario.

### 3. Let practice count without moving a review early

Compare the local calendar day of the completed round to the lesson's due
day immediately before that round. A review is due on or after that date,
whether opened from a section or from today's session.

| Completed round | Passed | Did not pass |
| --- | --- | --- |
| Learn a new lesson | Box 1, due tomorrow | Stays new |
| Review early | Keep box and due date | Keep box and due date |
| Review when due or overdue | Advance one box, capped at 5 | Box 1, due tomorrow |

A due pass schedules the next interval from the day of the review, even
in box 5. An early review still counts in history, recent results, time,
clean rate and activity. Show the actual grade and a note such as
`extra practice · due in 2 days` for either outcome. Leaving a round
early, mixed practice and section placement keep their existing effects.

**Upgrade.** Preserve the box and due date each learner has at upgrade.
Replay existing records with their original meaning. Apply the new rule
to newly written rounds. Keep all existing files intact. Opening the
dashboard, installing the update or restarting it cannot by itself
reschedule a lesson. No release-date cutoff or user migration step.

**Today's session.** Offer up to three due lessons, oldest first. Keep
outline order for ties. A completed review counts toward the three
whether it passes or fails. Refresh the due count after the reviews.

| Due now | New lessons left | What the learner sees |
| --- | --- | --- |
| More than three | Yes | Three reviews, then a choice to keep reviewing or open the next new lesson |
| One to three | Yes | Reviews followed by the next new lesson's page |
| None | Yes | The next new lesson's page on Enter |
| One or more | No | Up to three reviews at a time while any remain |
| None | No | A caught-up message with the next review date |

**The choice after three reviews.** When both due and new lessons remain,
keep focus on the session row. Show the remaining count and both actions
in the session pane. For example, after starting with 20 due, show

```text
3 reviews complete · 17 still due

Enter   Continue reviewing
n       Learn I A
```

- Enter starts the oldest remaining review in the next batch of up to
  three. Recompute the choice after each batch.
- `n` opens the next new lesson's page in outline order. Enter on that
  page starts its learn round. Backing out before starting restores the
  choice. A custom lesson without a page starts directly as it does today.
  Taking the new lesson leaves all 17 reviews due. After the learn round,
  plan a fresh session.
- Offer `n` only at this choice on the session row. Use a contextual
  help hint. No extra row, modal or change to Vim's `n` command. If only
  one action remains, Enter takes it. Never count the optional lesson
  as an unfinished review or require it to finish the batch.

No daily cap, automatic launch or penalty for stopping.
A round abandoned in Vim ends the session as today. Opening a lesson
outside the session still works at any time.

With everything learned and nothing due, the session plan is empty.
Replace the start invitation with “All caught up” and show “Next review
tomorrow” or the earliest later calendar date. Enter there stays on the
dashboard. Sections and mixed practice remain available.

## Constraints

- Keep the 53 built-in lessons, their IDs and order. Retain ten goals per
  learn or review round, twenty per section review and existing mixed lengths.
  Retain the first demo, automatic advance and hidden keys during review.
- Vim determines the result of a solution. Any route still counts. Keep
  clean at par plus two keys without a hint, passing at eight out of ten,
  and intervals of 1, 3, 7, 14 and 30 days. Keep section placement in box 3.
- Preserve the learner's mappings, custom drill loading and record history.
  Never execute a custom solution. Keep typed keys out of the records.
- Keep both the shell and runner usable at 80×24. The panel must leave
  the prompt readable after it displays feedback and settles at its final
  height. Keep signs local to the practice buffer and preserve buffer text.

## Acceptance

### Goals

- **visible-destination** — In terminal Vim at 80×24 and 80×40, exercise
  a visible separator from both directions, the distant `cli.go` example,
  an off-screen nonblank scroll target and a file jump. Check the prompt
  once the panel is drawn. For an off-screen target the cue identifies
  the destination without a hint. When the target enters view it is
  marked. Reset restores the same target. Solving, skipping or closing
  leaves no stale mark. Verify the text is unchanged.
- **unambiguous-mark** — With stock matchparen loaded by a vimrc, target
  the closing bracket of `()` from the opening bracket. Only the target
  gets a bracket highlight in a shell round. A separate Vim keeps its
  normal behavior. With highlights disabled, verify no sign or target
  paint appears. Check that search and jump scenarios retain their clues.
- **under-cursor** — Check generated one-character edit sites under
  the cursor across every lesson. Their prompts never say “highlighted”.
  Verify both insertion sides and replacement text in representative goals.
- **rounds-fill** — Exercise all ten generated goals on every suitable
  snippet in the existing Vim suite. Keep at least two suitable snippets
  per generator lesson. Outside paragraphs, no generated cursor target
  is on an empty line. Also check ten goals through the normal shell
  learn and review paths, including scenarios.

### Feedback and lessons

- **shorter-route** — In the `user.name` example, `W` earns a plain clean
  result. Both `3w` and `www` earn clean with `shorter: W`. Test a route
  below par, an edit containing Esc, a hint, a skip, a miss, a custom
  drill and the final goal. Check the next goal still opens immediately.
- **lesson-examples** — Exercise a non-comment edit and a comment with
  each of `I` and `A`. Check indentation and line endings in Vim. Inspect
  a sample of ten rounds for variety and plausible edits. Aim for fewer
  than half comments overall. Use fixed examples for automated checks so
  a random draw cannot fail the build. Verify the four updated pages
  render in the shell and their examples agree with the keys.

### Scheduling

- **due-only** — Learn on Monday and pass four early reviews that day.
  Stay in box 1, due Tuesday. Pass on Tuesday to reach box 2, due Friday.
  Score 6/10 on Wednesday and keep Friday. Verify the score, recent
  history and “extra practice” result. Fail on Friday to return to box 1,
  due Saturday. Also test overdue passes, a due pass in box 5 and a
  completion across local midnight.
- **preserve-progress** — Replay five same-day legacy passes. Retain box
  5 and its original due date. Append a new early failure, reload from
  disk and confirm the same schedule and one more round in history.
  Repeat with a new due pass and check the next 30-day interval. Verify
  legacy files byte for byte and exercise a placed lesson.
- **session-choice** — Test 20, 4, 3, 1 and 0 due with new lessons left.
  At 80×24 verify both choices are visible with 17 still due. Test `n`,
  Esc, Enter to continue reviewing and separately `n`, Enter to learn.
  With four due, Enter after three starts the remaining review. With
  three due it opens the new lesson's page. Include a failed review,
  backing out of a lesson page, and leaving Vim early.
  No completed review repeats in the same batch and no unplayed lesson
  changes state. With no new lessons, offer only real due reviews.
- **caught-up** — Cover tomorrow and a later date. Enter on the session
  row launches nothing. Opening a known lesson from its section still
  starts a review. Check the dashboard and README describe the same rules.

## Decisions and scope

The December 25 design review settled the following choices.

- Describe a distant destination and keep its marker. Requiring both
  endpoints on screen would exclude useful long jumps on small terminals.
- Put a shorter route in the existing Last line. Preserve the clean grade
  and the pace of the next goal.
- Treat early practice as practice on either outcome. Preserve progress
  already earned. After three reviews with a backlog, Enter continues
  reviewing and `n` opens the optional new lesson.
- Keep the current curriculum while trying these improvements. Defer
  the proposed `w or W` lesson and the blanket `0 ^ $` shortcut filter.
  Feedback can teach a shorter route when a learner goes over par. It
  cannot show why to choose between equally short routes.

Also out of scope are changes to the terminal handoff, dashboard animation,
panel orientation, grading, key capture, default target colour and review
intervals. Keep the existing automatic advance. No new telemetry.

## Delivery and handoff

The implementation session should start here and read
[CONTRIBUTING.md](../../../CONTRIBUTING.md). The archived draft is for
context only. Start with a failing example for the behavior being changed.
Use temporary state and drill directories for testing. Keep each slice
passing `just check` and record any terminal checks skipped by the environment.

1. **Goals** covers `visible-destination`, `unambiguous-mark`,
   `under-cursor` and `rounds-fill`. Start in `autoload/vimshed.vim`
   around goal selection, loading, highlights, checks and rendering.
   Verify the viewport after the panel has taken its space. Update
   generator wording in the lesson files and the README. Extend
   `test/vimshed.vim` with deterministic terminal fixtures.
2. **Feedback and lessons** covers `shorter-route` and `lesson-examples`.
   Use the par, key count and solution already available at `s:Finish`
   and `s:Outcome`. Recheck the first slice's viewport cases with long
   feedback. Update `lessons/insert-line.md`, `delete.md`, `s.md`,
   `yank-put.md` and the README's description of clean solves.
3. **Scheduling** covers `due-only`, `preserve-progress`,
   `session-choice` and `caught-up`. Integrate the Vim round writer
   with Go's `Record`, `State` and `Plan`, dashboard actions and results
   in `main.go`, session pane and help in `view.go`, tests and README.
   A version field on new lesson round records is the suggested way to
   distinguish rules during replay. Test unversioned fixtures separately
   from new writer output. The current `TestState` documents the old rule.

### After implementation

Try the changes for a week in ordinary practice. Keep a short manual note
when a target requires guessing, when a shorter suggestion changes the
next attempt, or when the backlog gets in the way. Try one session after
a gap and one early review. If the word motions still feel interchangeable
on unfamiliar text, revisit a small set of contrasting goals. If the
suggestions mostly repeat familiar keys, narrow when they appear. No
additional tracking or curriculum work is required for this trial.
