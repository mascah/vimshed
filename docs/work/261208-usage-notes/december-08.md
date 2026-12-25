# Usage notes: goals you can see, a schedule that resists cramming, clearer lessons

Status: shaped, not started. Scope and order settled with the author on
2026-12-08, from the author's notes on several sessions with Vimshed.

## Problem

The author's notes were checked against the code, and where a claim could be
tested, against generated goals sampled in headless Vim. The counts below are
from 300 goals a cursor lesson and 150 an edit lesson.

Goals that cannot be seen or are not worth doing:

- **A target on an empty line shows nothing.** `matchaddpos` has no cell to
  paint there. 14 of 300 `h j k l` goals, about one every other round. The
  learner moves about until `j` or `k` happens to land on it.
- **Matching brackets hide the target.** The stock matchparen plugin paints
  both brackets of a pair and wins over the shed's highlight, so on `()` both
  light up alike and neither is the target's colour.
- **A one-character target sits under the cursor.** In `x r`, `s`, and `i a`,
  150 of 150 generated goals start with the cursor on the single highlighted
  character. A focused block cursor covers it; an unfocused one shows
  `DiffText` through, red in Vim's default scheme. The goal says
  "highlighted", and nothing visibly is.
- **The target's colour cannot be found.** `ShedTarget` links to `DiffText` by
  default and a vimrc can set it, but the README does not say so.
- **A line-edge key does the goal as well or better.** Only goals within
  reach of `h j k l x` are thrown away. 27 of 300 `W B E` targets were the
  last character of the line, and for 13 of them `$` beat par.

Scheduling:

- **A pass promotes a lesson whether or not it was due.** Five passed rounds
  in one hour put a lesson in box 5, due in 30 days. `TestState` asserts a
  promotion one second after the learn round.
- **Every session teaches a new lesson**, however many reviews are overdue.
  With four due, the plan is three reviews and a new lesson.

Lessons:

- Both `I A` generators write comments, so the lesson reads as a lesson on
  commenting.
- `w b e` and `W B E` are separate lessons, and no goal makes the learner
  choose between them. With two keys of margin, `www` for `W` is clean.
- The `d` page teaches `d$` with no word that `D` is the same.
- The `s` page does not say that `:s` is something else.
- The `y p P` page's example is `ddp`; its generators drill `yyp` and `ywP`.

Shell:

- **The screen from before `shed` flashes** between the dashboard and Vim
  when a round starts. Bubble Tea leaves the alternate screen before it runs
  Vim, and Vim enters its own only after the learner's vimrc has loaded.
- **The spring cannot be seen.** Harmonica grows the mastery bar and the
  12-cell bar of the last round for about 0.7 s. With few solid lessons the
  mastery bar is near empty, and the author never noticed either.

## Intended behavior

v3 terms keep their meaning. A **cursor goal** is one that moves the cursor
and leaves the text; an **edit goal** changes its place.

### Goals

- Only the paragraph lesson (`{ }`) can draw a generated cursor goal on an
  empty line. For that goal, a sign beside the empty line marks the target
  and the prompt says “Move to the marked blank line.” The line stays empty.
- A generated cursor goal is thrown away when `0`, `^`, or `$`, pressed once
  from the goal's start, lands on its target. A goal whose own solution uses
  one of `0 ^ _ $` is exempt, so `0 ^ _ $` keeps its goals.

  > From the `r` of `return cfg.load(path)`, `EE` lands on the closing
  > parenthesis, the last character of the line. `$` gets there in one key,
  > so the goal is not drawn.

- In a round the shell started, matchparen's highlighting is off. On `()`
  only the shed's target is highlighted.
- A generated edit goal whose place is one character, with the cursor
  starting on it, says "under the cursor" and does not say "highlighted".

  > Delete the character under the cursor.
  >
  > Add ctx as the last argument, just before the parenthesis under the
  > cursor.

- The README says that the target's colour is the `ShedTarget` highlight
  group and shows a `highlight ShedTarget …` line for a vimrc.

### Scheduling

- A passed review round moves a lesson up a box only when the lesson was due
  on the day of the round. A passed round on a lesson that is not due yet
  changes neither its box nor its due date.
- A round that is not passed returns a known lesson to the first box, due or
  not, as now. A passed learn round still puts a new lesson in the first
  box. Placement by a section review is unchanged.
- After a passed round that came early, the shell's result line says so in
  place of a box move: `not due yet · due in 2 days`.
- Today's session is still a review round for each of up to three due
  lessons, oldest first. A learn round on the next new lesson follows only
  when no more than three lessons are due, so that the session's reviews
  clear what is due.

  > Twenty lessons learned on Monday are all due on Tuesday. Tuesday's
  > session is three reviews and no new lesson, and so is each session after
  > it until three or fewer are due.

- The session pane's sentence about what a session is, and the README's,
  say the same.
- When every lesson is learned and none is due, today's session is complete.
  The pane says “All caught up. Next review tomorrow” when the earliest due
  date is tomorrow, or gives the next review date when it is later. Enter
  on the session row keeps the learner on the dashboard.
- A lesson can still be opened from its section at any time. Rounds on a
  lesson that is not due are extra practice that moves nothing unless they
  are not passed.

### Lessons

- **`I A`**: at least two generators use `I` and at least two use `A`, and at
  most one of each writes a comment. Each goal reads as an edit someone would
  make on that line: a list marker or a keyword in front, a comma, colon, or
  brace at the end. The lesson may take more filetypes to find such lines.
- **A new lesson, `w or W`**, follows `W B E` in Along the line. Use `W`
  to reach the start of the next whitespace-delimited WORD. Use `w` for
  the next word start within a WORD such as `user.profile.name()`. Each
  authored scenario has a par route using uncounted motions from one
  family (`w b e` or `W B E`). No sequence of uncounted motions from the
  other family can reach the target within par plus two keys. Counted
  motions are valid answers and earn the usual grade. A ten-goal learn or
  review round includes at least three par routes from each family.

  > Start on the `u` of `user` in `return user.profile.name() || fallback`.
  > One `W`, six presses of `w`, or `6w` all reach the first `|`. The
  > counted answer takes two keys and is clean. From the same start, `ww`
  > reaches the `p` of `profile`. The first `w` lands on the dot.

- **`d`**: the page says in a sentence that `D` is short for `d$` and is
  taught in `dd cc D C`.
- **`s`**: the page says in a sentence that `:s`, the substitute command, is
  a different thing with its own lesson in Ex.
- **`y p P`**: the page's example is `yyp` duplicating a line. `ddp` stays
  under "When to use it".

### Shell

- When a round starts, the terminal goes from the dashboard to Vim without
  showing what was on screen before `shed` ran.
- Each dashboard bar shows its current value on the first frame, at its
  existing width and in its existing colours. The shell draws the bars
  without Harmonica or a frame tick for animation.

## Constraints

- Records are not rewritten. State is replayed from them, so the due rule
  applies to past rounds as well; see Decisions.
- Quitting `shed` restores the terminal as it does now. A Vim that cannot be
  started is still reported on the dashboard. `:!` and Ctrl-Z inside the
  round's Vim work as they do now.
- Only the Vim the shell starts is changed. Matchparen in the learner's
  other Vims is untouched.
- Every lesson with generators can draw ten valid generated goals on each
  snippet offered for a ten-goal round. Each such lesson has at least two
  suitable snippets. Every built-in lesson supplies ten goals through the
  shell's normal learn and review paths, including lessons made of scenarios.
- The clean margin, the pass mark, the boxes, and their intervals do not
  change.
- `just check` passes.

## Acceptance

- **no-empty-target**: over 300 generated `h j k l` goals, none has a target
  on an empty line. Check the same condition for each generated cursor
  goal in the per-snippet suite outside the paragraph lesson.
- **paragraph-target**: use two functions separated by an empty line. From
  inside the first function, the sign marks the separator, the prompt says
  “Move to the marked blank line,” and `}` solves the goal. From inside
  the second function, `{` solves a goal on the same marked separator.
  In both cases the buffer text is identical before and after the move.
- **no-line-edge-shortcut**: over 300 generated goals each of `w b e` and
  `W B E`, none has a target that `0`, `^`, or `$` reaches from its start.
  `0 ^ _ $` still fills a round.
- **rounds-still-fill**: the headless suite finds at least two suitable
  snippets per lesson with generators and solves ten generated goals on
  each suitable snippet. For every built-in lesson, the shell's learn and
  review requests each supply ten goals, including authored scenarios where
  the lesson uses them.
- **matchparen-off**: in a round started from the shell with a vimrc that
  loads matchparen, with the cursor on the `(` of `()`, the `)` is not
  highlighted.
- **under-cursor-wording**: the headless suite fails if any generated goal's
  place is one character with the cursor on it and its text contains
  "highlighted". It passes for every lesson.
- **target-colour-doc**: the README names `ShedTarget` and shows how to set
  it.
- **promote-when-due**: a passed review on the day a lesson is due moves it
  from box 1 to box 2, due in three days. A second passed review the same
  day leaves it in box 2 with the same due date. Five passed rounds in one
  day leave a new lesson in box 1, due tomorrow.
- **early-fail**: a review that is not passed two days before a box 3 lesson
  is due returns it to box 1, due the next day.
- **early-pass-said**: after a passed round on a lesson that is not due, the
  result line reads `not due yet · due in N days`.
- **learn-after-backlog**: with new lessons remaining and four lessons due,
  the plan is three reviews. With three due, it is three reviews and a
  learn round. With none due, it is the learn round alone.
- **session-complete**: with every lesson learned and none due, the plan is
  empty. The pane shows the next review date or “Next review tomorrow” in
  its caught-up message. Pressing Enter on the session row leaves the
  dashboard open. Opening a lesson from its section still starts a review.
- **insert-line-variety**: over 100 generated `I A` goals, fewer than half
  write a comment, and both keys appear.
- **word-choice**: `w or W` is in `outline.json` after `big-word`, its page
  renders in the shell, and a learn round runs to its summary. Check the
  three-goal minimum for each family in ten-goal learn and review rounds.
  For each authored scenario and variant, check that the target is
  unreachable in up to par plus two uncounted motions from the other
  family, including combinations of its three keys. In the page's
  `user` to `||` example, both `W` and `6w` finish clean.
- **page-fixes**: the `d` page names `D`, the `s` page names `:s`, and the
  `y p P` example types `yyp`.
- **no-flash**: the author starts five rounds in Ghostty and does not see the
  earlier screen between the dashboard and Vim. This cannot be checked
  headless.
- **no-spring**: a result with five clean goals out of ten shows six filled
  cells and six empty cells in the 12-cell bar on the first frame. The
  dashboard schedules no animation tick. After `go mod tidy`, `go.mod`
  has no direct or indirect requirement on Harmonica.

## Decisions

- **An early pass changes nothing, rather than restarting the interval.**
  Restarting it from the day of the early round would let a learner who
  practises a lesson every day push its due date ahead forever, and it would
  never be promoted. Leaving the date alone means it always arrives.
- **Old records are replayed under the new rule.** A cutoff date would be a
  second rule to carry. The cost is that lessons promoted by same-day rounds
  drop to where spaced rounds alone would have put them, the author's
  included. No record is lost and nothing has to be done, so the change is
  not breaking in the sense of `CONTRIBUTING.md`; the pull request's body
  says what a learner will see.
- **No daily cap on new lessons.** The author wants to be able to do more on
  a day with time to spare. Holding back the learn round while more than
  three lessons are due limits the backlog without a cap.
- **A completed session stays complete.** Offering the soonest-due lesson
  for early review would keep offering the same lesson after each pass,
  since its due date stays fixed. Sections provide access to extra practice.
- **Leitner boxes stay.** That spaced practice beats massed practice is well
  supported (Cepeda et al. 2006). The 1, 3, 7, 14, 30 ladder is convention,
  and the evidence for expanding gaps over equal ones is mixed (Karpicke and
  Roediger 2007). SM-2 and FSRS are fitted to recall of facts, and there are
  54 lessons, not thousands of cards. What was wrong was that the boxes did
  not enforce the spacing, which promote-when-due fixes. The references are
  from memory and were not reread for this spec.
- **The line-edge rule covers `0`, `^`, and `$` only.** They are the
  shortcuts the author ran into, and one key each. A general search for any
  shorter route through keys the learner already knows would need the runner
  to know the order lessons are taught in.
- **The rule applies before the learner has met `$`.** `w b e` comes before
  `0 ^ _ $`. A goal that a later key makes pointless is still not worth
  drilling, and one rule is simpler than one that reads the outline.
- **Wording, not a different start, for a target under the cursor.** The
  terminal draws the cursor, so the shed cannot show a highlight beneath it,
  and starting elsewhere would turn a lesson on `x` into one on moving.
- **Matchparen is turned off rather than outranked.** With the shed's match
  given priority, the bracket under the cursor would be the target and still
  hidden, and the other bracket would be the one lit.
- **`w or W` uses authored scenarios in its own lesson.** Mixing targets
  in one round lets the learner choose the motion. Authored lines make the
  punctuation stops and the balance of families predictable. The two
  earlier lessons each keep their three keys.
- **Commenting stays in `I A`**, once for each key. In stock Vim `I# ` is
  how a line is commented; `gcc` needs the optional `comment` package.
- **Harmonica is removed, not made louder.** The dashboard is read at a
  glance on the way into a round.
- **The flash is fixed on the way in only.** The gap on the way back is the
  time between Vim exiting and the shell redrawing, with no vimrc to load,
  and the author did not report one. Emptying Vim's `t_te` to close it would
  also change `:!` and Ctrl-Z.

## Open questions

None of meaning. One of feasibility, settled by slice 4: whether entering
the alternate screen again just before Vim starts removes the flash in
Ghostty. If it does not, the slice is reported back with what was seen, not
widened.

## Out of scope

- **A vertical split** between the panel and the practice buffer. Deferred
  by the author on 2026-12-08.
- **A pause on a solved edit goal** before the next one loads. Considered
  and dropped by the author on 2026-12-08 as not worth doing. v3's decision
  that rounds advance by themselves stands.
- A different scheduler, other intervals, or a different clean margin.
- A different default colour for `ShedTarget`.
- An audit of every lesson for habits beyond the line-edge rule.
- A lesson contrasting other pairs, such as `f` and `t`.

## Delivery

Slices in the agreed order, a pull request each. Each leaves `just check`
passing.

1. **Goals** (no-empty-target, paragraph-target, no-line-edge-shortcut,
   rounds-still-fill, matchparen-off, under-cursor-wording, target-colour-doc).
   `fix(runner)`. The two throw-away rules join `s:Keep` in
   `autoload/vimshed.vim`. Show the sign column in the practice window for
   an empty paragraph target and clear the sign when that goal ends.
   Matchparen goes off in `vimshed#Run` or on the command line in
   `main.go`'s `start`. The wording is in the generators of
   `x-r.md`, `s.md`, and `insert.md`, and in any other lesson the new suite
   check finds. Write the suite checks first and watch them fail.
2. **Scheduling** (promote-when-due, early-fail, early-pass-said,
   learn-after-backlog, session-complete). `fix(shell)`. Update `State`,
   `Plan`, and `moved` in `shed.go` and `main.go`. Remove the soonest-due
   fallback from `Plan`. Update the session pane in `view.go` and the README.
   Update `TestState` for due and early reviews, cover both zero-due cases
   in `TestPlan`, and exercise Enter on a completed session through the
   dashboard.
3. **Lessons** (insert-line-variety, word-choice, page-fixes).
   `feat(lessons)`. `lessons/insert-line.md`, a new scenario lesson and its line
   in `outline.json`, and three pages. The lesson count in `shed_test.go`
   and the README's sample screen go from 53 to 54. The new lesson becomes
   the next new one for a learner already past Along the line.
4. **Flash** (no-flash). `fix(shell)`. `start` in `main.go` runs Vim through
   a command that enters the alternate screen and clears it before Vim
   starts. Needs the author's eyes in Ghostty; `test/typing.sh` shows only
   that a round still runs end to end.
5. **Spring** (no-spring). `refactor(shell)`. The spring, the frame tick,
   and `grow` leave `main.go` and `view.go`. Keep the `theme.bar` interface
   in `theme.go` and render its filled and empty cells directly. The current
   Bubbles progress renderer imports Harmonica even for a static bar. After
   removing the imports of Harmonica and Bubbles progress, run `go mod tidy`.
