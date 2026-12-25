" Run from the repository root with vim -Nu NONE -i NONE -n -es -S test/vimshed.vim
" Set VIMSHED_SECTION=foundations to check the solutions of one section only.
let s:state = tempname()
let g:vimshed_state_dir = s:state . '/initial'
let g:vimshed_drill_dir = s:state . '/custom'
let g:vimshed_demo_delay = 0
" The suite writes thousands of throwaway records; syncing each to disk
" took most of its time.
set nofsync
call setline(1, 'An unsaved edit in the original window')
let s:original = bufnr('%')
let s:root = fnamemodify(expand('<sfile>:p'), ':h:h')
execute 'set runtimepath^=' . escape(s:root, '\, ')
runtime plugin/vimshed.vim

function! s:Panel() abort
  return join(getbufline(winbufnr(1), 1, '$'), "\n")
endfunction

function! s:Records() abort
  let dir = g:vimshed_state_dir
  return map(sort(readdir(dir, {name -> name =~# '^\d\+-.*\.json$'})), 'json_decode(readfile(dir . "/" . v:val)[0])')
endfunction

function! s:Last() abort
  " The next goal's started record follows a solved one at once.
  return filter(s:Records(), 'index(["round", "started", "placed"], v:val.result) < 0')[-1]
endfunction

function! s:Drill(id) abort
  for lesson in vimshed#drills#Lessons()
    for drill in lesson.drills
      if drill.id ==# a:id
        return copy(drill)
      endif
    endfor
  endfor
  throw 'No drill ' . a:id
endfunction

" A round of the named drills, of a kind that schedules nothing by default.
function! s:Round(ids, ...) abort
  let goals = map(copy(a:ids), 's:Drill(v:val)')
  return {'kind': get(a:, 1, 'free'), 'lesson': get(goals[0], 'lesson', ''), 'goals': goals}
endfunction

" A lesson's round of ten as the shell lays it out: generated goals then up
" to three scenarios, or its scenarios in turn. A third argument asks for
" the first goal to be demonstrated.
function! s:Lesson(id, kind, ...) abort
  let lesson = filter(vimshed#drills#Lessons(), 'v:val.id ==# a:id')[0]
  let drills = lesson.drills
  let goals = has_key(lesson, 'generators')
        \ ? repeat([{'generated': 1, 'lesson': a:id}], 10 - len(drills[: 2])) + drills[: 2]
        \ : map(range(10), 'drills[v:val % len(drills)]')
  return {'kind': a:kind, 'lesson': a:id, 'goals': goals, 'demo': get(a:, 1, 0)}
endfunction

" A section review of five goals from each lesson, placing `place` if passed.
function! s:Section(id, place) abort
  let goals = []
  for s:lesson in filter(vimshed#drills#Lessons(), 'v:val.section ==# a:id')
    call extend(goals, s:Lesson(s:lesson.id, 'section').goals[: 4])
  endfor
  return {'kind': 'section', 'lesson': '', 'section': a:id, 'name': a:id, 'goals': goals, 'place': a:place}
endfunction

function! s:Rounds() abort
  return map(filter(s:Records(), 'v:val.result ==# "round"'), '[v:val.kind, v:val.clean, v:val.passed]')
endfunction

" A headless Vim raises InsertLeave by itself but not TextChanged or
" CursorMoved, so they are raised by hand after typing.
function! s:Type(keys) abort
  call feedkeys(a:keys, 'xt')
  doautocmd TextChanged
  doautocmd CursorMoved
endfunction

function! s:Solve() abort
  call s:Type(vimshed#drills#Raw(vimshed#Task().tokens))
endfunction

" Solves the first clean goals of the round at par and skips the rest.
function! s:Play(clean) abort
  for s:goal in range(10)
    if s:goal < a:clean
      call s:Solve()
    else
      ShedSkip
    endif
  endfor
endfunction

" Whether the whole prompt is in the panel's rows at 80 columns.
function! s:Prompted() abort
  let rows = 0
  for line in getbufline(winbufnr(1), 1, '$')
    let rows += 1 + (strdisplaywidth(line) - 1) / 80
    if line ==# vimshed#Task().goal
      return rows <= winheight(1)
    endif
  endfor
  return 0
endfunction

" Whether h j k l and x alone could do a goal within the clean threshold.
" x only deletes within a line, so an edit is in reach only when each changed
" line is the old one with characters taken out, few enough to delete. A
" cursor goal is searched key by key in a scratch window.
function! s:Walkable(task) abort
  let limit = a:task.par + 2
  if a:task.lines !=# a:task.expected
    if len(a:task.lines) != len(a:task.expected)
      return 0
    endif
    let cost = 0
    for index in range(len(a:task.lines))
      let [old, new] = [a:task.lines[index], a:task.expected[index]]
      if old !=# new
        if old !~# '\V' . join(map(split(new, '\zs'), 'escape(v:val, "\\")'), '\.\{-}')
          return 0
        endif
        let cost += strchars(old) - strchars(new)
      endif
    endfor
    return cost <= limit
  endif
  " Each line up or down takes a key.
  if abs(a:task.target[0] - a:task.position[0]) > limit
    return 0
  endif
  new
  call setline(1, a:task.lines)
  call cursor(a:task.position)
  let frontier = [winsaveview()]
  let seen = {}
  let found = 0
  for depth in range(limit + 1)
    if !empty(filter(copy(frontier), '[v:val.lnum, v:val.col + 1] == a:task.target'))
      let found = 1
      break
    endif
    let next = []
    for view in frontier
      for key in ['h', 'j', 'k', 'l']
        call winrestview(view)
        noautocmd execute 'normal!' key
        let state = filter(winsaveview(), 'index(["lnum", "col", "curswant"], v:key) >= 0')
        if !has_key(seen, string(state)) && abs(state.lnum - a:task.target[0]) < limit - depth
          let seen[string(state)] = 1
          call add(next, state)
        endif
      endfor
    endfor
    let frontier = next
  endfor
  bwipeout!
  return found
endfunction

" Whether a cursor goal's keys reach its target before the last one, which
" would make par more than it takes, as f then a ; that finds nothing more.
function! s:Early(task) abort
  new
  call setline(1, a:task.lines)
  let early = 0
  for length in range(1, a:task.par - 1)
    call cursor(a:task.position)
    execute 'normal!' vimshed#drills#Raw(a:task.tokens[: length - 1])
    let early = early || [line('.'), col('.')] == a:task.target
  endfor
  bwipeout!
  return early
endfunction

" Types into a real Vim and waits for its screen to show the pattern.
function! s:Typed(keys, pattern) abort
  call term_sendkeys(s:term, a:keys)
  for attempt in range(100)
    call term_wait(s:term, 50)
    let screen = join(map(range(1, term_getsize(s:term)[0]), 'term_getline(s:term, v:val)'), "\n")
    if screen =~# a:pattern
      break
    endif
  endfor
  call assert_match(a:pattern, screen)
  return screen
endfunction

" What the practice window of the Vim in the terminal holds, read from inside
" it: an expression evaluated there, sent back through a file.
function! s:Ask(expression) abort
  let answer = s:state . '/answer'
  call delete(answer)
  call term_sendkeys(s:term, printf(":call writefile([json_encode(%s)], '%s.part') | call rename('%s.part', '%s')\r",
        \ a:expression, answer, answer, answer))
  for attempt in range(100)
    if filereadable(answer)
      return json_decode(readfile(answer)[0])
    endif
    call term_wait(s:term, 50)
  endfor
  throw 'No answer to ' . a:expression
endfunction

" A generated cursor goal on cli.go from a fixed place, as a round would
" draw it.
function! s:Hop(position, solution) abort
  return {'id': 'paragraph-generated', 'lesson': 'paragraph', 'ft': 'go', 'moves': 1, 'cue': 1,
        \ 'lines': readfile(s:root . '/_snippets/cli.go'), 'position': a:position, 'solution': a:solution,
        \ 'goal': 'Move onto the highlighted character.'}
endfunction

try
  " Lessons load in outline order, Foundations first. The shell's tests check
  " the sections and the map.
  call assert_equal(['modes', 'hjkl', 'word', 'insert'], map(vimshed#drills#Lessons()[: 3], 'v:val.id'))
  let s:outline = json_decode(join(readfile(s:root . '/lessons/outline.json'), "\n"))
  let s:order = flattennew(map(copy(s:outline), 'v:val.lessons'))
  call assert_equal(filter(copy(s:order), 'index(map(vimshed#drills#Lessons(), "v:val.id"), v:val) >= 0'),
        \ map(vimshed#drills#Lessons(), 'v:val.id'))
  " page-shape: every page has a key table naming each pinned key, an example
  " with the text before and after, when to use it, and a trap, in about 150
  " to 250 words. Every lesson file is in the outline.
  for s:file in glob(s:root . '/lessons/*.md', 0, 1)
    call assert_true(index(s:order, fnamemodify(s:file, ':t:r')) >= 0, s:file . ' is not in the outline')
  endfor
  " lesson-files: every outline lesson is a Markdown page, and no lesson
  " content is left in Vimscript or in loose JSON.
  call assert_equal(sort(copy(s:order)), sort(map(glob(s:root . '/lessons/*.md', 0, 1), 'fnamemodify(v:val, ":t:r")')))
  call assert_equal(['outline.json'], filter(readdir(s:root . '/lessons'), 'v:val !~# "\\.md$"'))
  call assert_equal([], glob(s:root . '/autoload/vimshed/skills', 0, 1))
  for s:lesson in filter(vimshed#drills#Lessons(), 'has_key(v:val, "page")')
    let s:text = join(s:lesson.page, "\n")
    call assert_match('\n| Key | What it does |\n| --- | --- |\n| ', s:text, s:lesson.id)
    let s:cells = join(map(filter(copy(s:lesson.page), 'v:val =~# "^| "'), 'split(v:val, " | ")[0]'), "\n")
    for s:pair in s:lesson.keys
      call assert_match('\V`\s\?' . escape(s:pair[0], '\') . '\s\?`', s:cells, s:lesson.id . ' table lacks ' . s:pair[0])
    endfor
    let s:example = matchstr(s:text, '\n## Example\n\zs.\{-}\ze\n## ')
    call assert_true(count(s:example, "\n```") >= 4, s:lesson.id . ' needs a before and an after')
    call assert_match('\n## When to use it\n.*\n## The trap\n', s:text, s:lesson.id)
    call assert_inrange(150, 260, len(split(s:text)), s:lesson.id . ' page length')
  endfor

  " round-length, auto-advance, keys-pinned: a learn round of ten on the
  " first lesson, its first goal demonstrated before it is handed over.
  let s:first = vimshed#drills#Lessons()[0]
  call vimshed#Start(s:Lesson(s:first.id, 'learn', 1))
  call assert_match('Learn  ' . s:first.title . '  ·  1/10', s:Panel())
  call assert_match('Keys  i  ', s:Panel())
  call assert_match('\n      Esc  come back', s:Panel())
  call assert_notmatch('Last:', s:Panel())
  let s:task = vimshed#Task()
  call assert_equal(s:task.lines, getline(1, '$'))
  call assert_equal(s:task.position, [line('.'), col('.')])
  call s:Solve()
  call assert_match('2/10', s:Panel())
  call assert_match(printf('Last: %d keys · par %d · clean', s:task.par, s:task.par), s:Panel())
  call assert_match('Keys  i  ', s:Panel())
  call assert_equal('clean', s:Last().result)
  call assert_equal('', maparg('<CR>', 'n'))
  for s:goal in range(1, 9)
    call assert_match(printf('%d/10', s:goal + 1), s:Panel())
    if s:goal < 8
      call s:Solve()
    else
      ShedSkip
    endif
  endfor
  " summary: the clean count and time, each goal that was not clean, Enter out.
  call assert_match('8 of 10 clean  ·  \d:\d\d  ·  passed', s:Panel())
  call assert_match('Not clean:\n  9\. .*skipped · par \d\+ · try ', s:Panel())
  call assert_match('Last: skipped', s:Panel())
  call assert_equal('<Cmd>ShedNext<CR>', maparg('<CR>', 'n'))
  call feedkeys("\<CR>", 'xt')
  " learn-pass, as the record the shell schedules from.
  call assert_equal([['learn', 8, 1]], s:Rounds())
  call assert_equal(s:first.id, filter(s:Records(), 'v:val.result ==# "round"')[0].technique)
  call assert_equal(s:original, bufnr('%'))
  call assert_equal('An unsaved edit in the original window', getline(1))
  call assert_true(&modified)

  " teach-first-meeting, demo-not-counted, highlight, auto-check, no-f-keys.
  call vimshed#Start(s:Round(['quoted-item', 'quoted-item'], 'learn'))
  call assert_match('Keys  ci"  change inside the quotes', s:Panel())
  call assert_equal(s:Drill('quoted-item').lines, getline(1, '$'))
  call assert_equal('w', strpart(getline('.'), col('.') - 1, 1))
  call assert_equal(repeat([''], 6), map(['<F5>', '<F6>', '<F7>', '<F8>', '<F9>', '<CR>'], 'maparg(v:val, "n")'))
  call assert_notmatch('F\d', s:Panel())
  call assert_equal(1, len(getmatches()))
  call assert_match('"widget"', getmatches()[0].pattern)
  call assert_equal(3, search(getmatches()[0].pattern, 'nw'))
  call setline(line('.') + 1, 'Collateral edit')
  execute "normal! ciwratchet\<Esc>"
  call assert_match('Collateral edit', s:Panel())
  call feedkeys('\r', 'xt')
  call assert_match('widget', getline('.'))
  call assert_notmatch('differs', s:Panel())
  call s:Type("ci\"ratchet\<Esc>")
  call assert_match('2/2', s:Panel())
  call assert_match('Last: 11 keys · par 11 · clean', s:Panel())
  call assert_equal(['clean', 11], [s:Last().result, s:Last().keys])
  " par-grading: other keys within par plus two are clean; plus three is not.
  call s:Type("lhvecratchet\<Esc>")
  call assert_match('Last: 13 keys · par 11 · clean', s:Panel())
  call assert_equal('clean', s:Last().result)
  call vimshed#Start(s:Round(['quoted-item', 'quoted-item']))
  call s:Type("lhlhcwratchet\<Esc>")
  call assert_match('Last: 14 keys · par 11 · try c i " r a t c h e t <Esc>', s:Panel())
  call assert_equal('unclean', s:Last().result)
  " not-clean-shown: the summary lists it again, with the long way round.
  call s:Type("xxxxxxiratchet\<Esc>")
  call assert_match('0 of 2 clean', s:Panel())
  call assert_match('  1\. Change the first item’s name to "ratchet"\.  14 keys · par 11 · try c i "', s:Panel())
  call assert_match('  2\. .*15 keys · par 11 · try c i "', s:Panel())
  call assert_equal(1, count(s:Panel(), 'Repeated x'))
  call assert_notmatch('·  passed\|not passed', s:Panel())
  " shorter-route: a clean goal that took more than par names the par solution
  " on the line about the last goal, and the next goal is up all the same. At
  " or below par, with a hint, skipped, missed, or custom, nothing is added.
  let s:hop = {'id': 'big-word-generated', 'lesson': 'big-word', 'ft': 'text', 'moves': 1, 'position': [1, 8],
        \ 'lines': ['return user.name || fallback'], 'solution': 'W', 'goal': 'Move onto the highlighted character.'}
  for [s:kind, s:goal, s:keys, s:words] in [
        \ ['learn', {}, 'W', '1 keys · par 1 · clean'],
        \ ['learn', {}, '3w', '2 keys · par 1 · clean · shorter: W'],
        \ ['review', {}, 'www', '3 keys · par 1 · clean · shorter: W'],
        \ ['section', {}, 'www', '3 keys · par 1 · clean · shorter: W'],
        \ ['mixed', {}, 'www', '3 keys · par 1 · clean · shorter: W'],
        \ ['review', {}, 'lhwww', '5 keys · par 1 · try W'],
        \ ['review', {}, '\hW', '2 keys · par 1 · hint · try W'],
        \ ['review', {}, '\s', 'skipped · par 1 · try W'],
        \ ['review', {'solution': 'www'}, 'W', '1 keys · par 3 · clean'],
        \ ['review', {'custom': 1, 'target': '|', 'expected': s:hop.lines}, 'www', '3 keys · par 1 · clean'],
        \ ['review', s:Drill('quoted-item'), "lhci\"ratchet\<Esc>", '13 keys · par 11 · clean · shorter: c i " r a t c h e t <Esc>']]
    let s:goal = has_key(s:goal, 'id') ? s:goal : extend(copy(s:hop), s:goal)
    call vimshed#Start({'kind': s:kind, 'lesson': 'big-word', 'section': 's', 'name': 's', 'goals': [s:goal, s:goal]})
    call s:Type(s:keys)
    call assert_match('·  2/2\n.*\nLast: \V' . escape(s:words, '\') . '\m\n', s:Panel(), s:kind . ' ' . s:keys)
    " The last goal's line is the summary's.
    call s:Type(s:keys)
    call assert_match('done\n\nLast: \V' . escape(s:words, '\') . '\m\n', s:Panel(), s:kind . ' ' . s:keys)
  endfor
  " Where the panel has no room for it, the shorter way gives way to the goal.
  let [s:height, s:width] = [&lines, &columns]
  set lines=24 columns=80
  let s:goals = map(range(2), {_ -> extend(s:Drill('quoted-item'), {'solution': 'ci"ratchet<Esc>',
        \ 'goal': 'Change the first item’s name to "ratchet", ' . repeat('and leave the others alone, ', 3) . 'please.'})})
  call vimshed#Start({'kind': 'learn', 'lesson': 'line-ops', 'goals': s:goals})
  call s:Type("lhci\"ratchet\<Esc>")
  call assert_match('clean · shorter: c i " r a t c h e t <Esc>\n', s:Panel())
  call assert_true(s:Prompted())
  call s:Type("xxxGdd")
  call assert_match('·  2/2\n.*Last: 13 keys · par 11 · clean\n.*differs', s:Panel())
  call assert_true(s:Prompted())
  let [&lines, &columns] = [s:height, s:width]
  ShedClose

  " No detection pattern remains.
  for s:file in glob(s:root . '/autoload/**/*.vim', 0, 1)
    call assert_equal([], filter(readfile(s:file), 'v:val =~? "detect"'), s:file)
  endfor
  " hint-direct: the first hint shows the keys and spoils the goal however
  " few keys follow; a second plays the demo.
  call vimshed#Start(s:Round(['quoted-item', 'quoted-item']))
  call feedkeys('\h', 'xt')
  call assert_match('Hint  c i " r a t c h e t <Esc>', s:Panel())
  call s:Type("ci\"ratchet\<Esc>")
  " The hint key itself counts as one.
  call assert_match('Last: 12 keys · par 11 · hint · try c i "', s:Panel())
  call assert_equal('unclean', s:Last().result)
  call feedkeys('\h', 'xt')
  normal! x
  call feedkeys('\h', 'xt')
  call assert_match('widget', getline('.'))
  call assert_notmatch('Hint  c i', s:Panel())
  " A learner's own buffer-local Enter survives the panel redrawing.
  call vimshed#Start(s:Round(['shipping-status']))
  nnoremap <buffer> <CR> <Nop>
  call feedkeys('\h', 'xt')
  call assert_equal('<Nop>', maparg('<CR>', 'n'))
  nunmap <buffer> <CR>
  call feedkeys('\s', 'xt')
  call assert_match('0 of 1 clean', s:Panel())
  call assert_equal('skipped', s:Last().result)

  " key-count, mapping-aware, insert-dot.
  call vimshed#Start(s:Round(['pending-jobs']))
  call s:Type("ciwqueued\<Esc>j.j.")
  call assert_match('Last: 14 keys · par 14 · clean', s:Panel())
  inoremap jk <Esc>
  call vimshed#Start(s:Round(['pending-jobs']))
  call s:Type('ciwqueuedjkj.j.')
  call assert_match('Last: 14 keys · par 14 · clean', s:Panel())
  iunmap jk
  " Keys still queued when a goal is solved cannot leak into working out the
  " next goal's target.
  nnoremap Q ci"ratchet<Esc>j
  call vimshed#Start(s:Round(['quoted-item', 'pending-jobs']))
  call s:Type('Q')
  call assert_match('2/2', s:Panel())
  call assert_equal(repeat(['queued'], 3), map(copy(vimshed#Task().expected), 'matchstr(v:val, "\"\\zs\\w\\+\\ze\"$")'))
  nunmap Q
  call vimshed#Start(s:Round(['pending-jobs']))
  call s:Type("ciwq.\<BS>ueued\<Esc>jciwqueued\<Esc>jciwqueued\<Esc>")
  call assert_match('Last: 34 keys · par 14 · try ', s:Panel())

  " cursor-target: a jump drill advances both steps with no check key.
  call vimshed#Start(s:Round(['find-loader']))
  call assert_equal([], getmatches())
  ShedCheck
  call assert_match('Move the cursor onto the definition', s:Panel())
  call s:Type("?^func loadItems\r")
  call assert_match('Found the definition', s:Panel())
  call s:Type("\<C-O>")
  call assert_match('1 of 1 clean', s:Panel())
  " Typed faster than the shed saw the first stop.
  call vimshed#Start(s:Round(['find-describe']))
  call s:Solve()
  call assert_match('1 of 1 clean', s:Panel())
  " A drill with a cursor target is solved when the cursor lands on it.
  let s:task = {'id': 'to-comma', 'section': 'custom', 'ft': 'text',
        \ 'lines': ['alpha, beta'], 'expected': ['alpha, beta'], 'target': [1, 6],
        \ 'goal': 'Move to the comma.', 'keys': 'f,'}
  call vimshed#Start({'kind': 'free', 'lesson': '', 'goals': [s:task]})
  call assert_equal([[1, 6, 1]], map(getmatches(), 'v:val.pos1'))
  call s:Type('x')
  call s:Type('f,')
  call assert_match('differs', s:Panel())
  ShedReset
  call s:Type('l')
  call assert_notmatch('clean', s:Panel())
  call assert_match('Right line', s:Panel())
  call s:Type('f,')
  call assert_match('Last: 3 keys · clean', s:Panel())
  ShedClose

  " highlight: nothing where finding the text is the exercise, or when off.
  call vimshed#Start(s:Round(['catalog-string']))
  call assert_equal([], getmatches())
  let g:vimshed_highlight = 0
  call vimshed#Start(s:Round(['quoted-item']))
  call assert_equal([], getmatches())
  unlet g:vimshed_highlight
  ShedClose

  " nothing-raw-persisted: no state file holds any of the text typed above.
  for s:name in readdir(g:vimshed_state_dir)
    call assert_notmatch('ratchet\|queued\|loadItems\|ci"', join(readfile(g:vimshed_state_dir . '/' . s:name)))
  endfor

  " one-front-end: the shell is the only way in, and :ShedNote stays.
  call assert_equal([0, 0, 0, 0, 0, 1], map([':Shed', ':ShedFocus', ':ShedFree', ':ShedCatalog', ':ShedLessons',
        \ ':ShedNote'], 'exists(v:val) == 2'))
  call assert_false(exists('*vimshed#Shed') || exists('*vimshed#Focus') || exists('*vimshed#Free'))
  call assert_equal([], glob(s:root . '/autoload/vimshed/map.vim', 0, 1) + glob(s:root . '/shed.vim', 0, 1))
  " round-length on a lesson with generators.
  call vimshed#Start(s:Lesson('quote', 'review'))
  for s:index in range(10)
    call assert_equal('quote', vimshed#Task().lesson)
    call assert_match(printf('Review  i" a"  ·  %d/10', s:index + 1), s:Panel())
    ShedSkip
  endfor
  call assert_match('0 of 10 clean.*not passed', s:Panel())
  ShedClose

  " box-by-round and learn-pass: a round leaves a record of its clean count
  " and whether it passed, which the shell schedules from.
  let g:vimshed_state_dir = s:state . '/rounds'
  call vimshed#Start(s:Lesson('dot', 'learn'))
  call s:Play(7)
  call assert_match('7 of 10 clean.*not passed: 8 of 10 clean passes', s:Panel())
  call vimshed#Start(s:Lesson('dot', 'review'))
  call assert_match('Review  \.  ·  1/10', s:Panel())
  call assert_notmatch('Keys  ', s:Panel())
  call s:Play(8)
  call assert_equal([['learn', 7, 0], ['review', 8, 1]], s:Rounds())
  " due-only: a lesson's round says which rule it is replayed by, and the day
  " it ended here, which its time alone does not in another time zone.
  for s:record in filter(s:Records(), 'v:val.result ==# "round"')
    call assert_equal([2, strftime('%Y-%m-%d', s:record.time)], [get(s:record, 'version'), get(s:record, 'date', '')])
  endfor
  " Left early: the goals done stay in the record and no round is recorded.
  let s:clean = len(filter(s:Records(), 'v:val.result ==# "clean"'))
  call vimshed#Start(s:Lesson('dot', 'review'))
  call s:Solve()
  call s:Solve()
  ShedClose
  call assert_equal(s:clean + 2, len(filter(s:Records(), 'v:val.result ==# "clean"')))
  call assert_equal(2, len(s:Rounds()))

  " section-skip: a passed section review places the lessons its request
  " names; one not passed places none. The diagnostic is gone.
  let g:vimshed_state_dir = s:state . '/section'
  call assert_false(exists('*vimshed#Diagnostic') || exists('*vimshed#progress#Diagnostic'))
  for s:file in glob(s:root . '/autoload/**/*.vim', 0, 1) + [s:root . '/README.md']
    call assert_equal([], filter(readfile(s:file), 'v:val =~? "diagnostic"'), s:file)
  endfor
  call vimshed#Start(s:Section('foundations', ['modes', 'word', 'insert']))
  call assert_match('Section review  foundations  ·  1/20', s:Panel())
  call assert_notmatch('Keys  ', s:Panel())
  for s:goal in range(20)
    if s:goal < 16
      call s:Solve()
    else
      ShedSkip
    endif
  endfor
  call assert_match('16 of 20 clean.*passed', s:Panel())
  call assert_match('3 lessons placed as known', s:Panel())
  ShedClose
  call assert_equal(['insert', 'modes', 'word'], sort(map(filter(s:Records(), 'v:val.result ==# "placed"'), 'v:val.technique')))
  let g:vimshed_state_dir = s:state . '/section-failed'
  call vimshed#Start(s:Section('foundations', ['modes', 'hjkl', 'word', 'insert']))
  for s:goal in range(20)
    if s:goal < 15
      call s:Solve()
    else
      ShedSkip
    endif
  endfor
  call assert_match('15 of 20 clean.*not passed: 16 of 20 clean passes', s:Panel())
  ShedClose
  call assert_equal([], filter(s:Records(), 'v:val.result ==# "placed"'))

  " mixed-round: goals from more than one lesson with no keys shown, and a
  " round record that names no lesson, so it moves no box.
  let g:vimshed_state_dir = s:state . '/mixed'
  let s:goals = s:Lesson('quote', 'mixed').goals[: 1] + s:Lesson('dot', 'mixed').goals[: 1]
  call vimshed#Start({'kind': 'mixed', 'lesson': '', 'goals': s:goals})
  call assert_match('Mixed practice  ·  1/4', s:Panel())
  call assert_notmatch('Keys  ', s:Panel())
  let s:lessons = {}
  for s:goal in range(4)
    let s:lessons[vimshed#Task().lesson] = 1
    call s:Solve()
  endfor
  call assert_equal(['dot', 'quote'], sort(keys(s:lessons)))
  call assert_match('4 of 4 clean', s:Panel())
  call assert_notmatch('passed', s:Panel())
  ShedClose
  let s:mixed = filter(s:Records(), 'v:val.result ==# "round"')
  call assert_equal([['mixed', 'mixed', 4, 4, 0]], map(copy(s:mixed),
        \ '[v:val.id, v:val.kind, v:val.clean, v:val.goals, has_key(v:val, "technique")]'))

  " timed: at the limit the round ends where it stands, and the goal under
  " way does not count. Goals that run out first come round again.
  let g:vimshed_state_dir = s:state . '/timed'
  call vimshed#Start({'kind': 'mixed', 'lesson': '', 'limit': 2, 'goals': s:goals})
  call assert_match('Mixed practice  ·  1  ·  0:0[12] left', s:Panel())
  for s:goal in range(5)
    call s:Solve()
  endfor
  call assert_match('Mixed practice  ·  6  ·', s:Panel())
  sleep 2500m
  call assert_match('5 of 5 clean  ·  0:02', s:Panel())
  ShedClose
  call assert_equal([['mixed', 5, 5]], map(filter(s:Records(), 'v:val.result ==# "round"'),
        \ '[v:val.kind, v:val.clean, v:val.goals]'))

  " A mixed round asking for more goals than it was given goes round them
  " until it has that many.
  let g:vimshed_state_dir = s:state . '/counted'
  call vimshed#Start({'kind': 'mixed', 'lesson': '', 'count': 6, 'goals': s:goals})
  call assert_match('Mixed practice  ·  1/6', s:Panel())
  for s:goal in range(6)
    call s:Solve()
  endfor
  call assert_match('6 of 6 clean', s:Panel())
  ShedClose


  " Playing solutions leaves the learner's history, @:, and clipboard alone,
  " and key names cannot pass for the letters inside them.
  let g:vimshed_state_dir = s:state . '/isolation'
  call histadd(':', 'write /dev/null')
  call histadd('/', 'learner search')
  let s:clip = has('clipboard_working') ? getreg('+') : ''
  if has('clipboard_working')
    set clipboard=unnamedplus
  endif
  call vimshed#Start(s:Lesson('global', 'learn'))
  call assert_match('Learn  :g', s:Panel())
  call assert_notmatch('g/', getreg(':'))
  call vimshed#Start(s:Lesson('search', 'learn'))
  call assert_equal(['write /dev/null', 'learner search'], [histget(':', -1), histget('/', -1)])
  if has('clipboard_working')
    call assert_equal(s:clip, getreg('+'))
    set clipboard=
  endif
  call vimshed#Start({'kind': 'free', 'lesson': '', 'goals': [{'id': 'line-start', 'ft': 'text',
        \ 'lines': ['total_cost = base + extra'], 'start': 'extra', 'goal': 'Move to the first column.',
        \ 'solution': '0'}]})
  let s:target = vimshed#Task().target
  for s:step in range(80)
    if [line('.'), col('.')] == s:target
      break
    endif
    call s:Type("\<Left>")
  endfor
  call assert_match('0 of 1 clean', s:Panel())
  call assert_match('Arrow keys', s:Panel())
  call assert_equal('unclean', s:Last().result)
  " A target that is a line is reached from any column.
  call vimshed#Start({'kind': 'free', 'lesson': '', 'goals': [{'id': 'file-bottom', 'line': 1, 'ft': 'python',
        \ 'start': 'import', 'lines': ['import json', '', 'def load(path):', '    pass', '', 'load(None)'],
        \ 'goal': 'Move to the last line of the file.', 'solution': 'G'}]})
  call s:Type(repeat('j', 40))
  call assert_match('of 1 clean', s:Panel())
  ShedClose

  " custom-fields: new fields open with their filetype and cursor and report
  " par; a v1 file still loads; a bad file is skipped.
  let g:vimshed_state_dir = s:state . '/custom-state'
  call mkdir(g:vimshed_drill_dir, 'p')
  call writefile([json_encode({'id': 'v1-drill', 'goal': 'Replace alpha with beta',
        \ 'lines': ['alpha'], 'expected': ['beta'], 'hint': 'Change a word',
        \ 'keys': 'ciwbeta<Esc>', 'why': 'Change replaces text.'})], g:vimshed_drill_dir . '/v1.json')
  call writefile([json_encode({'id': 'v2-drill', 'goal': 'Rename the port', 'ft': 'python',
        \ 'start': 'port', 'skill': 'objects', 'technique': 'quote', 'solution': 'f"ci"8443<Esc>',
        \ 'lines': ['host = "local"', 'port = "8080"'], 'expected': ['host = "local"', 'port = "8443"'],
        \ 'hint': 'Change inside the quotes.', 'why': 'ci" replaces the value.'})], g:vimshed_drill_dir . '/v2.json')
  call writefile(['{}'], g:vimshed_drill_dir . '/invalid.json')
  call writefile([json_encode({'id': 'rename-variable', 'goal': 'Quote it', 'technique': 'quote',
        \ 'lines': ['x = "a"'], 'expected': ['x = "b"'], 'hint': 'Inside quotes.',
        \ 'keys': 'ci"b', 'why': 'Quotes.'})], g:vimshed_drill_dir . '/clash.json')
  " custom-still-loads: a custom drill joins its lesson's rounds, after the
  " generated goals, with its par shown and its solution never run. A v2
  " technique id that was renamed finds the new lesson; one that is gone
  " leaves the drill in Custom.
  let g:ran = 0
  call writefile([json_encode({'id': 'never-run', 'goal': 'Rename the host', 'technique': 'quote',
        \ 'solution': ':let g:ran = 1<CR>', 'lines': ['host = "a"'], 'expected': ['host = "b"']})],
        \ g:vimshed_drill_dir . '/never-run.json')
  call writefile([json_encode({'id': 'old-paren', 'goal': 'Empty it', 'technique': 'paren',
        \ 'lines': ['f(x)'], 'expected': ['f()'], 'keys': 'di('})], g:vimshed_drill_dir . '/paren.json')
  call writefile([json_encode({'id': 'old-gone', 'goal': 'Empty it', 'technique': 'no-such-lesson',
        \ 'lines': ['f(x)'], 'expected': ['f()'], 'keys': 'di('})], g:vimshed_drill_dir . '/gone.json')
  let s:by_id = {}
  for s:lesson in vimshed#drills#Lessons()
    let s:by_id[s:lesson.id] = s:lesson
  endfor
  call assert_equal(1, len(filter(copy(s:by_id.bracket.drills), 'v:val.id ==# "old-paren"')))
  call assert_equal('custom', get(get(s:by_id, 'old-gone', {}), 'section', ''))
  let s:custom = filter(copy(s:by_id.quote.drills), 'get(v:val, "custom")')
  call assert_equal(['custom-rename-variable', 'never-run', 'v2-drill'], sort(map(copy(s:custom), 'v:val.id')))
  call vimshed#Start({'kind': 'review', 'lesson': 'quote',
        \ 'goals': repeat([{'generated': 1}], 7) + s:custom})
  for s:goal in range(10)
    if vimshed#Task().id ==# 'never-run'
      call assert_match('Rename the host', s:Panel())
      ShedHint
      call assert_match('Hint  : l e t', s:Panel())
    endif
    ShedSkip
  endfor
  call assert_match('try : l e t ', s:Panel())
  call assert_equal(0, g:ran)
  ShedClose
  call delete(g:vimshed_drill_dir . '/never-run.json')
  call vimshed#Start(s:Round(['v2-drill']))
  call assert_equal(['python', [2, 1]], [&l:filetype, [line('.'), col('.')]])
  call s:Type("f\"ci\"8443\<Esc>")
  call assert_match('Last: 10 keys · par 10 · clean', s:Panel())
  call assert_equal(['clean', 'quote'], [s:Last().result, s:Last().technique])
  call vimshed#Start(s:Round(['custom-rename-variable']))
  call s:Type("f\"ci\"b\<Esc>")
  call assert_match('Last: 7 keys · clean', s:Panel())
  call assert_equal(['clean', 'quote'], [s:Last().result, s:Last().technique])
  call vimshed#Start(s:Lesson('v1-drill', 'learn'))
  call assert_equal('alpha', getline(1))
  call s:Type("ciwbeta\<Esc>")
  call assert_match('2/10', s:Panel())
  call assert_match('Last: 8 keys · clean', s:Panel())
  ShedClose
  call delete(g:vimshed_drill_dir, 'rf')

  " visible-destination, in words: the way from a start to a target when no
  " mark shows it. Repeated text is counted, and what a count would leave
  " unclear gets an exact position.
  let s:cli = readfile(s:root . '/_snippets/cli.go')
  let s:text = ['  alpha = beta', '', '   ', '', "\tif (a || b) return name", 'name = username(name)', '`x` é x', 'end;']
  for [s:lines, s:from, s:to, s:words] in [
        \ [s:cli, [16, 1], [2, 1], 'Move to the second blank line above.'],
        \ [s:cli, [12, 3], [9, 1], 'Move to the first blank line above.'],
        \ [s:cli, [2, 1], [16, 1], 'Move to the second blank line below.'],
        \ [s:cli, [9, 1], [2, 1], 'Move to the first blank line above.'],
        \ [s:cli, [20, 2], [1, 1], 'Move to the first nonblank character of the first line.'],
        \ [s:cli, [5, 2], [31, 1], 'Move to the first nonblank character of the last line.'],
        \ [s:cli, [18, 2], [10, 1], 'Move 8 lines up to the first character of `func`.'],
        \ [s:cli, [5, 2], [13, 2], 'Move 8 lines down to the first character of the first `times`.'],
        \ [s:cli, [29, 2], [30, 2], 'Move 1 line down to the first character of `fmt`.'],
        \ [s:cli, [16, 1], [31, 1], 'Move to the first nonblank character of the last line.'],
        \ [s:cli, [21, 2], [17, 5], 'Move 4 lines up to the `*`.'],
        \ [s:text, [8, 1], [2, 1], 'Move to line 2, which is empty.'],
        \ [s:text, [8, 1], [4, 1], 'Move to the first blank line above.'],
        \ [s:text, [8, 1], [1, 1], 'Move to the first column of the first line.'],
        \ [s:text, [8, 1], [1, 14], 'Move to the last character of the first line.'],
        \ [s:text, [8, 1], [1, 11], 'Move to the first character of `beta` on the first line.'],
        \ [s:text, [1, 3], [5, 9], 'Move 4 lines down to the second `|`.'],
        \ [s:text, [1, 3], [5, 16], 'Move 4 lines down to the third character of `return`.'],
        \ [s:text, [1, 3], [5, 1], 'Move 4 lines down to column 1.'],
        \ [s:text, [1, 3], [6, 17], 'Move 5 lines down to column 17.'],
        \ [s:text, [6, 1], [6, 8], 'Move to the first character of `username` on this line.'],
        \ [s:text, [6, 1], [6, 21], 'Move to the last character of this line.'],
        \ [s:text, [8, 1], [7, 3], 'Move 1 line up to the second backtick.'],
        \ [s:text, [8, 1], [7, 5], 'Move 1 line up to the `é`.'],
        \ [s:text, [8, 1], [7, 8], 'Move 1 line up to the second `x`.']]
    call assert_equal(s:words, vimshed#drills#Describe(s:lines, s:from, s:to))
  endfor

  " A blank target has a sign and no paint, both gone at the end of the round,
  " and with the highlight off neither shows and the prompt says where to go.
  " Without a screen Vim keeps the cursor's line at the top of the window, so
  " a target in view is below it; the terminal checks the rest.
  let s:Signs = {-> map(sign_getplaced('%', {'group': '*'})[0].signs, 'v:val.lnum')}
  call vimshed#Start({'kind': 'free', 'lesson': 'paragraph', 'goals': [s:Hop([6, 3], '}'), s:Hop([9, 1], '}}')]})
  call assert_equal([[9], []], [s:Signs(), getmatches()])
  call assert_match('Move to the marked blank line\.', s:Panel())
  ShedCheck
  call assert_match('Move the cursor onto the marked blank line\.', s:Panel())
  call s:Solve()
  call assert_equal([[], 1], [s:Signs(), len(getmatches())])
  ShedSkip
  call assert_equal([[], []], [s:Signs(), getmatches()])
  let g:vimshed_highlight = 0
  call vimshed#Start({'kind': 'free', 'lesson': 'paragraph', 'goals': [s:Hop([12, 3], '{'), s:Hop([11, 2], 'e')]})
  call assert_equal([[], []], [s:Signs(), getmatches()])
  call assert_match('Move to the first blank line above\.', s:Panel())
  ShedCheck
  call assert_match('The cursor is not on the target line yet\.', s:Panel())
  call assert_notmatch('highlighted\|marked', s:Panel())
  ShedSkip
  call assert_match('Move to the last character of the first `name` on this line\.', s:Panel())
  ShedCheck
  call assert_match('Right line, but not the right character yet\.', s:Panel())
  unlet g:vimshed_highlight
  ShedClose

  " Searching and jumping by a name are the exercise, so their prompts stay.
  for [s:id, s:words] in [['search', 'Search \%(for\|back\)ward for "'], ['next-match', 'Move onto the \%(second\|third\) "'],
        \ ['file-jump', 'Jump to line \d\+\.\|highlighted\|Move ']]
    call vimshed#Start({'kind': 'free', 'lesson': s:id, 'goals': repeat([{'generated': 1}], 10)})
    for s:goal in range(10)
      call assert_match(s:words, s:Panel(), s:id)
      ShedSkip
    endfor
  endfor
  ShedClose

  " The prompt stays in the panel's rows on 24 lines, under a lesson's five
  " keys, the last goal's keys wrapped over two rows, and feedback.
  let [s:height, s:width] = [&lines, &columns]
  set lines=24 columns=80
  call vimshed#Start(s:Round(['join-call', 'join-sentence', 'join-list'], 'learn'))
  call s:Type("Aa\<Esc>")
  call assert_true(winheight(1) <= 12)
  call assert_true(s:Prompted())
  let [&lines, &columns] = [s:height, s:width]
  ShedClose

  " inbox: a range of lines, the filetype, and the note, nothing else.
  new
  setfiletype python
  call setline(1, ['one', 'two', 'three', 'four', 'five', 'six'])
  3,5ShedNote too many keystrokes
  let s:inbox = g:vimshed_state_dir . '/inbox'
  call assert_equal(1, len(readdir(s:inbox)))
  let s:entry = json_decode(readfile(s:inbox . '/' . readdir(s:inbox)[0])[0])
  call assert_equal(['ft', 'lines', 'note', 'time'], sort(keys(s:entry)))
  call assert_equal(['three', 'four', 'five'], s:entry.lines)
  call assert_equal(['python', 'too many keystrokes'], [s:entry.ft, s:entry.note])
  bwipeout!

  " A blocked state directory warns, and saving resumes once it clears.
  let g:vimshed_state_dir = s:state . '/blocked'
  call writefile(['This file blocks the state directory.'], g:vimshed_state_dir)
  call vimshed#Start(s:Round(['quoted-item', 'shipping-status']))
  ShedSkip
  call assert_match('Progress could not be saved', s:Panel())
  call delete(g:vimshed_state_dir)
  call s:Solve()
  call assert_notmatch('Progress could not be saved', s:Panel())
  call assert_equal(2, len(readdir(g:vimshed_state_dir)))
  ShedClose

  " variants-differ and solutions-valid: every drill, and several variants of
  " every template, solved by typing its own solution, clean at par.
  let g:vimshed_state_dir = s:state . '/solutions'
  let s:only = $VIMSHED_SECTION
  for s:lesson in vimshed#drills#Lessons()
    if !empty(s:only) && s:lesson.section !=# s:only
      continue
    endif
    " scenario-width: a lesson that relies on scenarios has four or more.
    if has_key(s:lesson, 'page') && !has_key(s:lesson, 'generators')
      call assert_true(len(s:lesson.drills) >= 4, s:lesson.id . ' needs four scenarios')
    endif
    for s:drill in s:lesson.drills
      if has_key(s:drill, 'vars')
        let s:first = vimshed#drills#Instance(s:drill)
        let s:differs = 0
        for s:attempt in range(30)
          let s:other = vimshed#drills#Instance(s:drill)
          let s:differs = s:differs || s:other.lines !=# s:first.lines || s:other.goal !=# s:first.goal
        endfor
        call assert_true(s:differs, s:drill.id . ' variants differ')
      endif
      for s:attempt in range(has_key(s:drill, 'vars') ? 4 : 1)
        call vimshed#Start({'kind': 'free', 'lesson': s:lesson.id, 'goals': [s:drill]})
        let s:task = vimshed#Task()
        call s:Solve()
        call assert_match(printf('Last: %d keys · par %d · clean', s:task.par, s:task.par), s:Panel(),
              \ s:drill.id . ' ' . string(get(s:task, 'variant', {})))
      endfor
    endfor
  endfor
  " A section of generated lessons only starts no round here.
  if exists(':ShedClose')
    ShedClose
  endif

  " snippet-set: at least 24 snippets of 20 to 40 lines across six kinds.
  let s:snippets = vimshed#drills#Snippets()
  call assert_true(len(s:snippets) >= 24, len(s:snippets) . ' snippets')
  call assert_equal([], map(filter(copy(s:snippets), 'len(v:val.lines) < 20 || len(v:val.lines) > 40'), 'v:val.name'))
  call assert_equal(['config', 'go', 'html', 'markdown', 'python', 'typescript'],
        \ uniq(sort(map(copy(s:snippets), 'index(["yaml", "toml", "json"], v:val.ft) >= 0 ? "config" : v:val.ft'))))
  let s:generated = filter(vimshed#drills#Lessons(), 'has_key(v:val, "generators") && (empty(s:only) || v:val.section ==# s:only)')

  " targets-from-vim and no-short-walk: on every snippet a lesson is offered,
  " a round of its goals is each solved clean at par by its own solution, and
  " none outside the lessons that teach them is in reach of h j k l x.
  let g:vimshed_state_dir = s:state . '/generated'
  let s:sites = {}
  for s:lesson in s:generated
    let s:walks = !empty(filter(flattennew(map(copy(s:lesson.keys), 'split(v:val[0])')),
          \ 'index(["h", "j", "k", "l", "x"], v:val) >= 0'))
    let s:suits = vimshed#drills#Suits(s:lesson, 10)
    call assert_true(len(s:suits) >= 2, s:lesson.id . ' has too few snippets')
    for s:snippet in s:suits
      call vimshed#Start({'kind': 'free', 'lesson': s:lesson.id,
            \ 'goals': repeat([{'generated': 1, 'snippet': s:snippet.name}], 10)})
      for s:goal in range(10)
        let s:task = vimshed#Task()
        let s:what = printf('%s on %s: %s from %s', s:lesson.id, s:snippet.name, s:task.solution, string(s:task.position))
        call assert_equal(s:snippet.lines, s:task.lines, s:what)
        if !s:walks
          call assert_false(s:Walkable(s:task), s:what . ' is in reach of h j k l x')
        endif
        " under-cursor: a one-character place is under the cursor, which may
        " cover its highlight, so the prompt does not send the learner to look.
        if !s:task.moves && strchars(s:task.place[2]) == 1
          call assert_equal(s:task.place[: 1], s:task.position, s:what)
          call assert_notmatch('highlighted', s:Panel(), s:what)
          " What the prompt asks for, by its own words, is what the keys do.
          let [s:row, s:col, s:char] = s:task.place
          let s:line = s:task.lines[s:row - 1]
          let [s:head, s:tail] = [strpart(s:line, 0, s:col - 1), strpart(s:line, s:col - 1 + len(s:char))]
          for [s:asks, s:Does] in [
                \ ['^Add \(\w\+\) .* just before the parenthesis under the cursor\.$', {text -> ', ' . text . s:char}],
                \ ['^Add \(\w\+\) .* just after the character under the cursor\.$', {text -> s:char . ', ' . text}],
                \ ['^Pass \(\w\+\) inside the empty parentheses\.$', {text -> s:char . text}],
                \ ['^Delete the character under the cursor\(\)\.$', {text -> text}],
                \ ['^Change the digit under the cursor to \(\d\)\.$', {text -> text}],
                \ ['^Replace the .* under the cursor with \(\w\+\)\.$', {text -> text}]]
            if s:task.goal =~# s:asks
              let s:sites[s:asks] = 1
              call assert_equal(s:head . s:Does(matchlist(s:task.goal, s:asks)[1]) . s:tail, s:task.expected[s:row - 1], s:what)
            endif
          endfor
        endif
        " rounds-fill: only { and } land on an empty line.
        if s:task.moves && s:lesson.id !=# 'paragraph'
          call assert_notequal('', s:task.lines[s:task.target[0] - 1], s:what)
        endif
        if s:task.moves
          call assert_false(s:Early(s:task), s:what . ' reaches its target before its last key')
        endif
        call s:Solve()
        call assert_match(printf('Last: %d keys · par %d · clean', s:task.par, s:task.par), s:Panel(), s:what)
      endfor
    endfor
  endfor

  call assert_true(!empty(s:only) || len(s:sites) == 6, 'edits under the cursor checked: ' . string(keys(s:sites)))

  " Ten goals as the shell lays them out, scenarios included, in both kinds.
  for s:lesson in s:generated
    for s:kind in ['learn', 'review']
      call vimshed#Start(s:Lesson(s:lesson.id, s:kind))
      call s:Play(10)
      call assert_match('10 of 10 clean.*passed', s:Panel(), s:lesson.id . ' ' . s:kind)
    endfor
  endfor

  " hop: a cursor lesson keeps the text and starts each goal where the last
  " one's target was. When no goal fits there, which happens about once in 300
  " goals, the next starts somewhere fresh, so one fresh start is allowed.
  call vimshed#Start({'kind': 'free', 'lesson': 'word', 'goals': repeat([{'generated': 1}], 10)})
  let s:tick = b:changedtick
  let s:previous = vimshed#Task()
  let s:hops = 0
  for s:goal in range(9)
    call s:Solve()
    let s:task = vimshed#Task()
    let s:hops += s:previous.target == s:task.position
    call assert_equal(s:task.position, [line('.'), col('.')])
    call assert_equal(s:tick, b:changedtick)
    let s:previous = s:task
  endfor
  call assert_true(s:hops >= 8, s:hops . ' of 9 goals started on the last target')
  ShedClose

  " generated-goal: a quotes goal highlights one string in a snippet of 20
  " lines or more and asks for a change; ci", the new text, and <Esc> solve it
  " clean. Its first learn round demonstrates the first goal.
  let g:vimshed_state_dir = s:state . '/generated-goal'
  let s:changed = 0
  for s:round in range(3)
    call vimshed#Start(s:Lesson('quote', 'learn', !s:round))
    for s:goal in range(10)
      let s:task = vimshed#Task()
      if !has_key(s:task, 'snippet')
        ShedSkip
        continue
      endif
      call assert_true(line('$') >= 20)
      call assert_equal(1, len(getmatches()))
      let s:mark = searchpos(getmatches()[0].pattern, 'nw')
      let s:string = matchstr(getline(s:mark[0]), '^"[^"]*"', s:mark[1] - 1)
      call assert_equal(line('.'), s:mark[0])
      call assert_true(!empty(s:string) && s:mark[1] <= col('.') && col('.') < s:mark[1] + len(s:string), s:string)
      let s:text = matchstr(s:task.goal, '^Change the highlighted string to "\zs.*\ze"\.$')
      if empty(s:text)
        ShedSkip
        continue
      endif
      let s:changed += 1
      call s:Type('ci"' . s:text . "\<Esc>")
      call assert_match('Last: \d\+ keys · par \d\+ · clean', s:Panel())
    endfor
    if s:changed
      break
    endif
  endfor
  call assert_true(s:changed > 0)

  " lesson-examples: I and A each do an edit that is not a comment, and a
  " comment, on lines indented and not. The places are fixed here, so a draw
  " cannot fail it, and each generator still finds them on its snippets.
  let s:edge = filter(vimshed#drills#Lessons(), 'v:val.id ==# "insert-line"')[0]
  let s:found = {}
  for s:snippet in vimshed#drills#Suits(s:edge, 10)
    for s:generator in s:edge.generators
      for s:place in matchstrlist(s:snippet.lines, s:generator.at)
        let s:found[s:snippet.lines[s:place.idx] . '|' . s:generator.keys] = 1
      endfor
    endfor
  endfor
  for [s:line, s:from, s:keys, s:typed, s:want] in [
        \ ['    def subtotal(self) -> Decimal:', 9, 'Iasync <Esc>', "Iasync \<Esc>", '    async def subtotal(self) -> Decimal:'],
        \ ['def fetch(url: str, timeout: float = 10.0) -> str:', 9, 'Iasync <Esc>', "Iasync \<Esc>",
        \   'async def fetch(url: str, timeout: float = 10.0) -> str:'],
        \ ['    unit_price: Decimal', 5, 'A | None<Esc>', "A | None\<Esc>", '    unit_price: Decimal | None'],
        \ ['    writer = csv.writer(sys.stdout)', 9, 'I# <Esc>', "I# \<Esc>", '    # writer = csv.writer(sys.stdout)'],
        \ ['    ordered = sorted(latencies_ms)', 9, 'A  # {note}<Esc>', "A  # TODO\<Esc>", '    ordered = sorted(latencies_ms)  # TODO']]
    call assert_true(has_key(s:found, s:line . '|' . s:keys), s:line . ' ' . s:keys)
    call vimshed#Start({'kind': 'free', 'lesson': 'insert-line', 'goals': [{'id': 'edge', 'ft': 'python', 'goal': 'Edit.',
          \ 'lines': ['before', s:line, 'after'], 'position': [2, s:from], 'solution': substitute(s:keys, '{note}', 'TODO', '')}]})
    call assert_equal(['before', s:want, 'after'], vimshed#Task().expected)
    call s:Type(s:typed)
    call assert_equal(['before', s:want, 'after'], getline(1, '$'))
    call assert_match('1 of 1 clean', s:Panel())
  endfor
  for [s:id, s:number, s:want] in [['missing-comma', 3, '^    "\w\+",$'], ['await-call', 3, '^        await \w\+(\w\+)$'],
        \ ['end-sentence', 4, '^- \u[a-z ]\+\.$']]
    for s:attempt in range(8)
      call vimshed#Start(s:Round([s:id]))
      let s:task = vimshed#Task()
      call assert_equal(s:number, s:task.position[0], s:id)
      call assert_true(s:task.position[1] > match(s:task.lines[s:number - 1], '\S') + 1, s:id . ' starts at the edge')
      call assert_match(s:want, s:task.expected[s:number - 1], s:id)
      call assert_equal(s:task.lines[: s:number - 2] + s:task.lines[s:number :],
            \ s:task.expected[: s:number - 2] + s:task.expected[s:number :], s:id)
    endfor
  endfor
  " A line with a comment already is not given a second one.
  call assert_equal([], filter(keys(s:found), 'v:val =~# "#.*|A  #"'))
  ShedClose

  " goals-differ: two rounds on one lesson do not give the same ten goals.
  let s:rounds = []
  for s:round in range(2)
    call vimshed#Start(s:Lesson('quote', 'review'))
    let s:goals = []
    for s:goal in range(10)
      call add(s:goals, [vimshed#Task().lines, vimshed#Task().position, vimshed#Task().solution])
      ShedSkip
    endfor
    call add(s:rounds, s:goals)
  endfor
  call assert_notequal(s:rounds[0], s:rounds[1])
  ShedClose

  " Real typing in a hidden terminal, where the main loop raises TextChanged
  " and CursorMoved and the demo runs on its timer.
  if has('terminal')
    let g:vimshed_state_dir = s:state . '/terminal'
    let s:vim = [v:progpath, '-Nu', 'NONE', '-i', 'NONE', '-n',
          \ '--cmd', 'set runtimepath^=' . escape(s:root, '\, '), '--cmd', 'runtime plugin/vimshed.vim',
          \ '--cmd', 'let g:vimshed_state_dir = ' . string(g:vimshed_state_dir),
          \ '--cmd', 'let g:vimshed_demo_delay = 30']
    " g:Learn starts a learn round of two goals on one drill, demonstrating
    " the first, as the shell does for a lesson never practised.
    let s:term = term_start(s:vim + ['--cmd', 'let g:Learn = {lesson, id -> vimshed#Start({"kind": "learn",'
          \   . ' "lesson": lesson, "demo": 1, "goals": repeat(filter(flattennew(map(vimshed#drills#Lessons(),'
          \   . ' "v:val.drills")), {_, drill -> drill.id ==# id}), 2)})}'],
          \ {'hidden': 1, 'term_rows': 30, 'term_cols': 80})
    call s:Typed(":call g:Learn('quote', 'quoted-item')\r", 'Watch')
    call s:Typed('', 'Change the first item')
    call assert_notmatch('Watch', s:Typed('', '\\h Hint'))
    call s:Typed('x', 'differs')
    call assert_notmatch('differs', s:Typed('\r', 'Item("widget"'))
    call s:Typed("ci\"ratchet\<Esc>", 'Last: 11 keys · par 11 · clean')
    call s:Typed('', '2/2')
    call s:Typed(":call g:Learn('jumplist', 'find-loader')\r", 'Watch')
    call s:Typed('', 'loadItems')
    call s:Typed('', '\\h Hint')
    call s:Typed("?^func loadItems\r", 'Found the definition')
    call s:Typed("\<C-O>", 'Last: 18 keys · par 18 · clean')
    " Insert mode at the end of a demo is left, and a typed . there is text.
    call s:Typed(":call g:Learn('dot', 'pending-jobs')\r", 'Watch')
    call term_sendkeys(s:term, 'i')
    call assert_notmatch('-- INSERT --', s:Typed('', '\\h Hint'))
    call s:Typed("ciwq.\<BS>ueued\<Esc>jciwqueued\<Esc>jciwqueued\<Esc>", 'Last: 34 keys · par 14 · try')
    call term_sendkeys(s:term, ":qa!\r")
    call term_wait(s:term, 100)
    execute 'bwipeout!' s:term

    " visible-destination: once the panel has taken its rows, the prompt names
    " a target out of view and points at the mark of one in view.
    for s:rows in [24, 40]
      let s:goals = [s:Hop([6, 3], '}'), s:Hop([12, 3], '{'), s:Hop([16, 1], '{{'), s:Hop([5, 2], '<C-D>'),
            \ s:Hop([28, 2], 'gg'), s:Hop([16, 1], '{{')]
      call writefile([json_encode({'kind': 'learn', 'lesson': 'paragraph', 'goals': s:goals})], s:state . '/hops.json')
      " As the shell does, before Vim has drawn its first screen.
      let s:term = term_start(s:vim + ['-c', printf("call vimshed#Start(json_decode(readfile('%s')[0]))",
            \ s:state . '/hops.json')], {'hidden': 1, 'term_rows': s:rows, 'term_cols': 80})
      let s:looks = '{"top": line("w0"), "bottom": line("w$"), "at": [line("."), col(".")], "text": getline(1, "$"),'
            \ . ' "paint": map(getmatches(), "v:val.group"), "signs": map(sign_getplaced("%", {"group": "*"})[0].signs, "v:val.lnum")}'
      for [s:number, s:target, s:words, s:keys] in [
            \ [1, 9, 'Move to the first blank line below\.', '}'],
            \ [2, 9, 'Move to the first blank line above\.', '{'],
            \ [3, 2, 'Move to the second blank line above\.', '{{'],
            \ [4, 13, 'Move 8 lines down to the first character of the first `times`\.', "\<C-D>"],
            \ [5, 1, 'Move to the first nonblank character of the first line\.', 'gg']]
        let s:what = printf('goal %d at 80x%d', s:number, s:rows)
        let s:screen = s:Typed('', s:number . '/6')
        let s:look = s:Ask(s:looks)
        let s:blank = empty(s:look.text[s:target - 1])
        let s:seen = s:look.top <= s:target && s:target <= s:look.bottom
        if s:rows == 24
          call assert_equal(s:number < 3, s:seen, s:what)
        endif
        call assert_match(s:seen ? s:blank ? 'Move to the marked blank line\.' : 'Move onto the highlighted character\.'
              \ : s:words, s:screen, s:what)
        call assert_equal(s:seen && s:blank, s:screen =~# '\n>>', s:what)
        call assert_equal([s:blank ? [s:target] : [], s:blank ? [] : ['ShedTarget']], [s:look.signs, s:look.paint], s:what)
        call assert_equal(s:cli, s:look.text, s:what)
        if s:number == 3
          " The mark shows when the target comes into view, the prompt keeps
          " still meanwhile, and Reset brings back the same goal.
          let s:goal = matchstr(s:screen, 'Move [^\n]*')
          let s:screen = s:Typed('12kzz', '\n>>')
          call assert_match('\V' . s:goal, s:screen, s:what)
          let s:screen = s:Typed(":ShedCheck\r", 'target line yet\|onto the marked blank line')
          call assert_match('\V' . s:goal, s:screen, s:what)
          call s:Typed('\r', s:rows == 24 ? 'if \*times' : '3/6')
          call assert_equal(s:look, s:Ask(s:looks), s:what)
          call assert_match('\V' . s:goal, s:Typed('', '3/6'), s:what)
        endif
        call term_sendkeys(s:term, s:keys)
      endfor
      call assert_equal([2], s:Ask(s:looks).signs)
      call assert_notmatch('\n>>', s:Typed(":ShedSkip\r", '5 of 6 clean'))
      let s:look = s:Ask(s:looks)
      call assert_equal([[], [], s:cli], [s:look.signs, s:look.paint, s:look.text])
      call term_sendkeys(s:term, ":qa!\r")
      call term_wait(s:term, 100)
      execute 'bwipeout!' s:term
    endfor

    " unambiguous-mark: in a round the shell starts, only the target bracket
    " is painted though the vimrc has matchparen on. Another Vim keeps it.
    let s:run = s:state . '/brackets'
    call mkdir(s:run . '/drills', 'p')
    call writefile(['set ruler', 'runtime plugin/matchparen.vim'], s:run . '/vimrc')
    call writefile([json_encode({'id': 'zz-close', 'goal': 'Move to the closing bracket.', 'lines': ['render() x'],
          \ 'start': '(', 'target': ')', 'solution': 'l'})], s:run . '/drills/close.json')
    call writefile([json_encode({'kind': 'review', 'lesson': 'zz-close', 'demo': v:false, 'place': [],
          \ 'drills': s:run . '/drills', 'goals': repeat([{'lesson': 'zz-close', 'drill': 'zz-close'}], 2)})],
          \ s:run . '/round.json')
    " matchparen does nothing without colours, and this Vim has none to pass on.
    let s:colours = {'hidden': 1, 'term_rows': 24, 'term_cols': 80, 'env': {'COLORS': '256'}}
    let s:bracketed = [v:progpath, '-Nu', s:run . '/vimrc', '-i', 'NONE', '-n']
    let s:term = term_start(s:bracketed + ['-c', 'set runtimepath^=' . escape(s:root, '\, '),
          \ '-c', 'call vimshed#Run(' . string(s:run . '/round.json') . ')'],
          \ s:colours)
    call s:Typed('', 'zz-close  ·  1/2')
    call s:Typed('hl', 'Right line')
    call assert_equal(['ShedTarget'], s:Ask('map(getmatches(), "v:val.group")'))
    call s:Typed('l', '2/2')
    call assert_equal(['ShedTarget'], s:Ask('map(getmatches(), "v:val.group")'))
    call term_sendkeys(s:term, ":qa!\r")
    call term_wait(s:term, 100)
    execute 'bwipeout!' s:term
    let s:term = term_start(s:bracketed, s:colours)
    call s:Typed("irender() x\<Esc>0fxhh", '1,8 ')
    call assert_equal(['MatchParen'], uniq(s:Ask('map(getmatches(), "v:val.group")')))
    call term_sendkeys(s:term, ":qa!\r")
    call term_wait(s:term, 100)
    execute 'bwipeout!' s:term

    " shell-round, from the runner's side: vimshed#Run plays the request in
    " the state directory, leaves out a drill that no longer loads, records
    " the round there, and quits Vim on Enter at the summary.
    let s:run = s:state . '/run'
    call mkdir(s:run, 'p')
    call writefile([json_encode({'kind': 'review', 'lesson': 'quote', 'demo': v:false, 'place': [],
          \ 'drills': s:state . '/no-drills', 'goals': [{'lesson': 'quote', 'drill': 'quoted-item'},
          \ {'lesson': 'quote', 'drill': 'gone'}]})], s:run . '/round.json')
    let s:term = term_start(s:vim + ['-c', 'call vimshed#Run(' . string(s:run . '/round.json') . ')'],
          \ {'hidden': 1, 'term_rows': 30, 'term_cols': 80})
    call s:Typed('', 'Review  i" a"  ·  1/1')
    call s:Typed("ci\"ratchet\<Esc>", '1 of 1 clean')
    call s:Typed("\r", '')
    for s:attempt in range(40)
      if term_getstatus(s:term) =~# 'finished'
        break
      endif
      call term_wait(s:term, 50)
    endfor
    call assert_match('finished', term_getstatus(s:term))
    let g:vimshed_state_dir = s:run
    call assert_equal([['review', 1, 1]], s:Rounds())
    execute 'bwipeout!' s:term
  endif
catch
  call add(v:errors, v:exception . ' at ' . v:throwpoint)
finally
  call delete(s:state, 'rf')
endtry

if !empty(v:errors)
  " -es shows messages only with 'verbose' set, and then on stderr.
  set verbose=1
  for s:error in v:errors
    echomsg s:error
  endfor
  cquit
endif
qa!
