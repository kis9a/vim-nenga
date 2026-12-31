" Runs an editor in a terminal of a real size and looks at its screen.
"   vim -Nu NONE -i NONE -n -es -S tools/screen.vim     (host: Vim with +terminal)
"   $NENGA_EDITOR: the editor under test, vim (default) or nvim
set encoding=utf-8 nomore
scriptencoding utf-8
let s:root = expand('<sfile>:p:h:h')
let s:editor = empty($NENGA_EDITOR) ? 'vim' : $NENGA_EDITOR
let s:nvim = s:editor =~# 'nvim'
" $NENGA_READERS: the editors that open the files written with s, separated by
" spaces.  Default: vim, nvim and the editor under test, if they are there.
let s:readers = split(empty($NENGA_READERS) ? 'vim nvim' : $NENGA_READERS)
let s:readers = filter(s:readers, 'executable(v:val)')
if index(s:readers, s:editor) < 0
  call add(s:readers, s:editor)
endif
" $NENGA_ONLY: a pattern for the names.  $NENGA_PART: 2/6 is the second of six parts.
let s:only = $NENGA_ONLY
let s:part = map(split($NENGA_PART, '/'), 'str2nr(v:val)')
let s:seen = 0
let s:fast = 'let g:nenga_test = {"now": 1798000000}'       " 2026-12-23
let s:failed = []
let s:count = 0

function! s:skip(name) abort
  let s:name = a:name
  let s:seen += 1
  return (s:only !=# '' && a:name !~# s:only) || (!empty(s:part) && s:seen % s:part[1] != s:part[0] - 1)
endfunction

function! s:start(rows, cols, setup) abort
  let l:script = tempname()
  call writefile(['set encoding=utf-8 rtp^=' . s:root, 'set shortmess+=I', 'runtime plugin/nenga.vim', s:fast] + a:setup, l:script)
  let l:argv = ['env', '-u', 'VIM', '-u', 'VIMRUNTIME', s:editor] + (s:nvim ? ['-u', 'NONE'] : ['-Nu', 'NONE', '-U', 'NONE'])
        \ + ['-i', 'NONE', '-n', '--cmd', 'set encoding=utf-8', '-S', l:script]
  let l:buf = term_start(l:argv, {'hidden': 1, 'term_rows': a:rows, 'term_cols': a:cols,
        \ 'env': {'TERM': 'xterm-256color', 'COLORS': '256', 'LC_ALL': 'en_US.UTF-8', 'COLORTERM': ''}, 'exit_cb': {-> 0}})
  call s:wait(l:buf, 600)
  return l:buf
endfunction

" Wait until the screen has not changed for {quiet} ms.
function! s:wait(buf, quiet) abort
  let l:last = ''
  let l:same = 0
  for l:i in range(400)
    call term_wait(a:buf, 50)
    let l:now = string(s:screen(a:buf))
    let l:same = l:now ==# l:last && l:now =~# '[^ '',\[\]]' ? l:same + 50 : 0
    if l:same >= a:quiet
      return
    endif
    let l:last = l:now
  endfor
endfunction

function! s:screen(buf) abort
  return map(range(1, term_getsize(a:buf)[0]), 'term_getline(a:buf, v:val)')
endfunction

" Text and colors of every cell.
function! s:cells(buf) abort
  return map(range(1, term_getsize(a:buf)[0]),
        \ {_, r -> map(term_scrape(a:buf, r), {_, c -> [empty(c.chars) ? ' ' : c.chars, c.fg, c.bg, and(c.attr, 0x3F)]})})
endfunction

function! s:type(buf, keys, quiet) abort
  call term_sendkeys(a:buf, a:keys)
  call s:wait(a:buf, a:quiet)
endfunction

function! s:eval(buf, expr) abort
  let l:file = tempname()
  call term_sendkeys(a:buf, ":call writefile([json_encode(" . a:expr . ")], '" . l:file . "_') | call rename('" . l:file . "_', '" . l:file . "')\r")
  for l:i in range(100)
    call term_wait(a:buf, 20)
    if filereadable(l:file)
      return json_decode(readfile(l:file)[0])
    endif
  endfor
  return 'no answer'
endfunction

function! s:stop(buf) abort
  call term_sendkeys(a:buf, "\<C-\>\<C-n>:qa!\r")
  call term_wait(a:buf, 100)
  if term_getstatus(a:buf) =~# 'running'
    call job_stop(term_getjob(a:buf), 'kill')
  endif
  execute 'bwipeout!' a:buf
endfunction

function! s:ok(value, what) abort
  let s:count += 1
  if !a:value
    call add(s:failed, s:name . ': ' . a:what)
  endif
endfunction

" The picture on the screen, as rows without the margins.
function! s:expected(args, message) abort
  let l:card = nenga#domain#card#compose(a:args[0], a:args[1], {'message': a:message, 'era': [], 'animals': {}})
  let l:rows = []
  let l:rest = l:card.line
  for l:i in range(l:card.rows)
    let l:row = ''
    while strwidth(l:row) < l:card.width
      let l:char = matchstr(l:rest, '^.')
      let l:row .= l:char
      let l:rest = l:rest[len(l:char) :]
    endwhile
    call add(l:rows, l:row)
  endfor
  return l:rows
endfunction

" All rows of the card are there, one below the other, at the same column.
" Returns the rows as they are on the screen.
function! s:check_card(buf, args, message) abort
  let l:screen = s:screen(a:buf)
  let l:rows = s:expected(a:args, a:message)
  let l:found = []
  for l:first in range(0, len(l:screen) - len(l:rows))
    let l:columns = {}
    for l:i in range(len(l:rows))
      let l:text = trim(l:rows[l:i])
      if l:text ==# ''
        continue
      endif
      let l:at = stridx(l:screen[l:first + l:i], l:text)
      let l:left = strwidth(matchstr(l:rows[l:i], '^ *'))
      let l:columns[l:at < 0 ? 'none' : strwidth(strpart(l:screen[l:first + l:i], 0, l:at)) - l:left] = 1
    endfor
    if len(l:columns) == 1 && !has_key(l:columns, 'none')
      let l:found = s:slice(l:screen[l:first : l:first + len(l:rows) - 1], str2nr(keys(l:columns)[0]), strwidth(l:rows[0]))
    endif
  endfor
  call s:ok(!empty(l:found), 'the card is on the screen')
  if empty(l:found)
    call s:ok(0, "\n" . join(l:screen, "\n"))
  endif
  call s:ok(join(l:screen) !~# 'E\d\+:', 'no error message')
  call s:ok(join(l:screen) !~# '\^\^', 'nothing but the text in the status line')
  return l:found
endfunction

" {width} cells of each row, from {column} on, without the blanks at the end.
function! s:slice(rows, column, width) abort
  let l:out = []
  for l:row in a:rows
    let l:text = ''
    let l:cell = 0
    for l:char in split(l:row, '\zs')
      if l:cell >= a:column && l:cell < a:column + a:width
        let l:text .= l:char
      endif
      let l:cell += strwidth(l:char)
    endfor
    call add(l:out, substitute(l:text, ' *$', '', ''))
  endfor
  return l:out
endfunction

" Write the file with s in the editor under test.  Then do in other editors
" what its first line says, and compare the screens.
function! s:letter(name, setup, args, message) abort
  if s:skip(printf('letter, %s %s', a:name, join(a:args)))
    return
  endif
  let l:dir = tempname()
  call mkdir(l:dir, 'p')
  let l:double = join(a:setup) =~# 'ambiwidth=double'
  let &ambiwidth = l:double ? 'double' : 'single'
  let l:buf = s:start(24, 100, a:setup + ['let g:nenga_message = json_decode(' . string(json_encode(a:message)) . ')',
        \ 'cd ' . l:dir])
  call s:type(l:buf, ':Nenga ' . join(a:args) . "\r", 200)
  call s:type(l:buf, 's', 300)       " while it is still moving
  let l:picture = s:check_card(l:buf, a:args, a:message)
  let l:file = l:dir . '/nenga-' . a:args[0] . '.txt'
  call s:ok(s:screen(l:buf)[-1] =~# 'nenga-' . a:args[0] . '\.txt', 'says the name: ' . s:screen(l:buf)[-1])
  call s:stop(l:buf)
  call s:ok(filereadable(l:file), 'the file is there')
  if !filereadable(l:file)
    return
  endif
  let &ambiwidth = 'single'
  if l:double                 " there it is measured as the reader sees it
    let l:picture = map(s:expected(a:args, a:message), 'substitute(v:val, " *$", "", "")')
  endif
  let l:first = readfile(l:file)[0]
  call s:ok(len(readfile(l:file)) == 2, 'two lines')
  call s:ok(strwidth(l:first) <= strwidth(s:expected(a:args, '')[0]), 'the first line fits: ' . l:first)
  call s:ok(l:first =~# 'vim-nenga', 'the name of the plugin')
  let l:how = [matchstr(l:first, 'vim \zs--clean')]
  let l:split = matchstr(l:first, ':\d\+vs')
  let l:least = str2nr(matchstr(l:first, '\d\+\ze\%(桁\|+ wide\)'))

  " [arguments, columns, does the picture appear].  The reader's own settings
  " are bad ones; the last row shows that they would spoil it.
  let l:open = []
  for l:reader in s:readers
    for [l:arguments, l:columns, l:good] in [[l:how, l:least, 1], [l:how, 80, 1], [['-u', 'NONE'], 100, 1],
          \ [l:how, l:least - 1, 0], [[], 100, 0]]
      call add(l:open, [l:reader . ' ' . join(l:arguments) . ' ' . l:columns, l:good, s:read(l:reader, l:arguments, l:columns, l:file)])
    endfor
  endfor
  for [l:what, l:good, l:buf] in l:open
    call s:wait(l:buf, 400)
    call s:type(l:buf, l:split . "\r", 400)
    let l:screen = s:screen(l:buf)
    let l:seen = s:slice(l:screen[1 : len(l:picture)], 0, strwidth(s:expected(a:args, '')[0]))
    call s:ok((l:seen ==# l:picture) == l:good, l:what . (l:good ? ' shows' : ' does not show') . " the same picture\n" . join(l:screen, "\n"))
    call s:ok(join(l:screen) !~# 'E\d\+:', l:what . ' has no error')
    call s:stop(l:buf)
  endfor
  call s:ok(readfile(l:file)[0] ==# l:first, 'reading changes nothing')
endfunction

" Open {file} as someone else would, with a home and settings of their own.
function! s:read(editor, arguments, columns, file) abort
  let l:home = tempname()
  call mkdir(l:home . '/nvim', 'p')
  let l:rc = ['set number relativenumber signcolumn=yes foldcolumn=2 breakindent linebreak showbreak=>> nowrap', 'set ambiwidth=double']
  call writefile(l:rc, l:home . '/.vimrc')
  call writefile(l:rc, l:home . '/nvim/init.vim')
  let l:buf = term_start(['env', '-u', 'VIM', '-u', 'VIMRUNTIME', a:editor] + a:arguments + ['-i', 'NONE', '-n', a:file],
        \ {'hidden': 1, 'term_rows': 24, 'term_cols': a:columns, 'exit_cb': {-> 0},
        \ 'env': {'HOME': l:home, 'XDG_CONFIG_HOME': l:home, 'XDG_STATE_HOME': l:home, 'XDG_DATA_HOME': l:home,
        \ 'TERM': 'xterm-256color', 'COLORS': '256', 'LC_ALL': 'en_US.UTF-8', 'COLORTERM': ''}})
  return l:buf
endfunction

" Where the file cannot go, or must not.
function! s:no_letter() abort
  if s:skip('letter, not written')
    return
  endif
  let &ambiwidth = 'single'
  let l:dir = tempname()
  call mkdir(l:dir . '/closed', 'p')
  call setfperm(l:dir . '/closed', 'r-xr-xr-x')
  for [l:to, l:lang, l:says] in [['closed', 'ja', '書き込めません'], ['closed', 'en', 'cannot write'], ['nowhere', 'en', 'cannot write']]
    let l:buf = s:start(24, 100, ['let g:nenga_dir = ' . string(l:dir . '/' . l:to)])
    call s:type(l:buf, ':Nenga 2027 ' . l:lang . "\r", 200)
    call s:type(l:buf, 's', 300)
    call s:ok(s:screen(l:buf)[-1] =~# l:says . '.*nenga-2027\.txt', l:to . ' says so: ' . s:screen(l:buf)[-1])
    call s:check_card(l:buf, [2027, l:lang], '')
    call s:ok(empty(glob(l:dir . '/*/*', 1, 1)), 'nothing is written')
    call s:stop(l:buf)
  endfor
  call setfperm(l:dir . '/closed', 'rwx------')

  call writefile(['mine'], l:dir . '/nenga-2027.txt')
  let l:buf = s:start(24, 100, ['let g:nenga_dir = ' . string(l:dir)])
  call s:type(l:buf, ":Nenga 2027 en\r", 200)
  call s:type(l:buf, 's', 300)
  call s:ok(readfile(l:dir . '/nenga-2027.txt') == ['mine'], 'the old file is kept')
  call s:ok(len(readfile(l:dir . '/nenga-2027-2.txt')) == 2, 'there is a second one')
  call s:ok(s:screen(l:buf)[-1] =~# 'nenga-2027-2\.txt', 'says the other name: ' . s:screen(l:buf)[-1])
  call s:stop(l:buf)
endfunction

" Open, look, close; the screen, options and windows are as before.
function! s:round(name, rows, cols, setup, args, message) abort
  if s:skip(printf('%s %dx%d %s', a:name, a:cols, a:rows, join(a:args)))
    return
  endif
  " The terminal has to agree on the width.
  let &ambiwidth = join(a:setup) =~# 'ambiwidth=double' ? 'double' : 'single'
  let l:setup = a:setup + (a:message ==# '' ? [] : ['let g:nenga_message = json_decode(' . string(json_encode(a:message)) . ')'])
  let l:buf = s:start(a:rows, a:cols, l:setup)
  let l:before = s:state(l:buf)
  call s:type(l:buf, ':Nenga ' . join(a:args) . "\r", 1500)
  call s:check_card(l:buf, a:args, a:message)
  call s:type(l:buf, 'q', 200)
  let l:after = s:state(l:buf)
  for l:key in keys(l:before)
    if type(l:before[l:key]) != type(l:after[l:key])
      call s:ok(0, l:key . ' could not be read: ' . string(l:before[l:key])[:300] . string(l:after[l:key])[:300] . join(s:screen(l:buf), "\n"))
      continue
    endif
    call s:ok(l:before[l:key] == l:after[l:key], l:key . ' is as before' . (l:key ==# 'cells' ? s:cell_difference(l:before.cells, l:after.cells)
          \ : ': ' . s:difference(l:before[l:key], l:after[l:key])))
  endfor
  call s:stop(l:buf)
endfunction

function! s:difference(a, b) abort
  if type(a:a) == v:t_list && type(a:b) == v:t_list && len(a:a) == len(a:b)
    return join(map(filter(range(len(a:a)), 'a:a[v:val] !=# a:b[v:val]'), 'string(a:a[v:val]) . " -> " . string(a:b[v:val])'))
  endif
  return string(a:a) . ' -> ' . string(a:b)
endfunction

function! s:cell_difference(a, b) abort
  let l:out = ''
  for l:row in range(len(a:a))
    if a:a[l:row] != a:b[l:row]
      let l:columns = filter(range(min([len(a:a[l:row]), len(a:b[l:row])])), 'a:a[l:row][v:val] != a:b[l:row][v:val]')
      let l:at = get(l:columns, 0, 0)
      let l:out .= printf("\n  row %d, columns %s, %s -> %s\n    %s\n    %s", l:row + 1, string(l:columns[:3]),
            \ string(get(a:a[l:row], l:at)), string(get(a:b[l:row], l:at)),
            \ join(map(copy(a:a[l:row]), 'v:val[0]'), ''), join(map(copy(a:b[l:row]), 'v:val[0]'), ''))
    endif
  endfor
  return l:out
endfunction

function! s:state(buf) abort
  let l:state = {
        \ 'options': s:eval(a:buf, 'split(execute("set all"), "\n")'),
        \ 'local options': s:eval(a:buf, 'split(execute("setlocal all"), "\n")'),
        \ 'colors': s:eval(a:buf, 'filter(split(substitute(execute("highlight"), "\n  *", " ", "g"), "\n"), "v:val !~# ''^Nenga''")'),
        \ 'layout': s:eval(a:buf, '[winlayout(), winrestcmd(), winsaveview(), tabpagenr("$"), tabpagenr(), tabpagenr("#"), win_getid(), winnr("#")]'),
        \ 'buffers': s:eval(a:buf, 'execute("ls!")'),
        \ 'autocmds': s:eval(a:buf, 'exists("#nenga_card#WinEnter")'),
        \ }
  call s:type(a:buf, ":redraw!\r", 150)
  let l:state.cells = s:cells(a:buf)
  return l:state
endfunction

execute 'set rtp^=' . s:root
let s:file = tempname() . '.txt'
call writefile(map(range(200), '"line " . v:val . " lorem ipsum 羊 dolor sit amet"'), s:file)
let s:edit = 'edit ' . s:file
let s:splits = [s:edit, '120', 'split', 'vsplit', 'normal! 50G', 'wincmd p', 'resize 4', 'wincmd p', 'vertical resize 20']

try
  call s:round('small', 22, 78, [], [2027, 'ja'], '')
  call s:round('small', 22, 78, [], [2027, 'en'], '')
  call s:round('smallest', 14, 74, [], [2027, 'ja'], '')
  call s:round('smallest', 17, 78, [], [2027, 'en'], '')
  call s:round('small, message', 22, 78, [], [2027, 'ja'], "山田様\n今年もよろしくお願いします 🐑")
  call s:round('small, message', 22, 78, [], [2028, 'en'], 'To everyone who still types :q! by reflex, and to the ones who do not, and more, and more, and more, and even more than that')
  call s:round('wide', 20, 180, [], [2034, 'ja'], 'é か゚ 👨‍👩‍👧 ok')
  call s:round('wide', 50, 200, s:splits, [2028, 'en'], '')
  call s:round('splits', 24, 100, s:splits, [2028, 'ja'], '')
  call s:round('splits, tabs', 26, 100, s:splits + ['tabnew', 'split', 'tabprevious', 'tabnext'], [2027, 'en'], '')
  call s:round('modified', 24, 90, [s:edit, 'set nohidden', 'normal! dd'], [2027, 'ja'], '')
  call s:round('options', 28, 100, ['set number relativenumber nowrap list cursorline cursorcolumn colorcolumn=20 signcolumn=yes foldcolumn=2 scrolloff=5 sidescrolloff=5 showbreak=>> linebreak breakindent spell hlsearch',
        \ 'set laststatus=2 showtabline=2 cmdheight=2 winheight=10 winminheight=2 winwidth=30 winminwidth=10 statusline=%f%=%l'] + s:splits + ['let @/ = "."'], [2027, 'ja'], 'よろしく')
  call s:round('no status line', 24, 90, ['set laststatus=0 showtabline=0 noequalalways'] + s:splits, [2027, 'en'], '')
  call s:round('ambiwidth', 24, 100, ['set ambiwidth=double'], [2027, 'ja'], '“よろしく” — ○△□…')
  call s:round('ambiwidth', 24, 100, ['set ambiwidth=double'], [2027, 'en'], 'α “hi” — …')
  call s:round('dark scheme', 24, 100, ['syntax on', 'set background=dark', 'colorscheme blue'] + s:splits, [2027, 'ja'], '')
  call s:round('cpoptions', 24, 100, ['set cpoptions+=C'], [2027, 'ja'], 'hello')
  if s:nvim
    call s:round('one status line', 26, 100, ['set laststatus=3 cmdheight=0 winbar=%f statuscolumn=%l'] + s:splits, [2027, 'en'], '')
  endif

  " Other ways out, and a changed terminal size.
  for [s:label, s:keys] in [['leave by gt', 'gt'], ['leave by :q', ":q\r"], ['leave by CTRL-W c', "\<C-w>c"], ['open twice', ":Nenga 2027 en\rq"]]
    if s:skip(s:label)
      continue
    endif
    let s:buf = s:start(24, 90, s:splits + (s:nvim ? ['set winbar=%f'] : []))
    let s:before = s:state(s:buf)
    call s:type(s:buf, ":Nenga 2027 ja\r", 300)
    call s:type(s:buf, s:keys, 400)
    let s:after = s:state(s:buf)
    for s:key in filter(keys(s:before), 'v:val !=# "buffers"')
      call s:ok(s:before[s:key] == s:after[s:key], s:key . ' is as before' . (s:key ==# 'cells' ? s:cell_difference(s:before.cells, s:after.cells) : ': ' . s:difference(s:before[s:key], s:after[s:key])))
    endfor
    call s:stop(s:buf)
  endfor

  for s:keys in [":q\r", "\<C-w>c", 'q']
    if s:skip('last tab, ' . strtrans(s:keys))
      continue
    endif
    let s:buf = s:start(24, 90, ['set number ruler showcmd'])
    let s:colours = s:eval(s:buf, 'execute("highlight NonText")')
    call s:type(s:buf, ":Nenga 2027 ja\r", 300)
    call s:type(s:buf, ":tabonly\r", 300)
    call s:type(s:buf, s:keys, 400)
    let s:got = s:eval(s:buf, '[tabpagenr("$"), winnr("$"), &buftype, &number, &ruler, &showcmd, &equalalways, &tabline, len(getmatches())]')
    call s:ok(s:got == [1, 1, '', 1, 1, 1, 1, '', 0], 'an empty ordinary window is left: ' . string(s:got))
    call s:ok(s:eval(s:buf, 'execute("highlight NonText")') ==# s:colours, 'the colors are back')
    call s:ok(join(s:screen(s:buf)) !~# 'E\d\+:', 'no error: ' . join(s:screen(s:buf)))
    call s:stop(s:buf)
  endfor

  if !s:skip('command-line window')
    let s:buf = s:start(24, 90, [])
    call s:type(s:buf, ":Nenga 2027 ja\r", 300)
    call s:type(s:buf, ":\<C-f>", 300)       " q: would be the q of the card
    call s:type(s:buf, ":Nenga 2028 ja\r", 300)
    call s:ok(join(s:screen(s:buf)) =~# 'command-line window first', 'says why not: ' . join(s:screen(s:buf)))
    call s:type(s:buf, ":call nenga#close()\r", 300)
    call s:type(s:buf, ":q\r", 1500)
    call s:check_card(s:buf, [2027, 'ja'], '')
    call s:type(s:buf, 'q', 300)
    let s:got = s:eval(s:buf, '[tabpagenr("$"), winnr("$"), &buftype]')
    call s:ok(s:got == [1, 1, ''], 'the card can still be closed: ' . string(s:got))
    call s:stop(s:buf)
  endif

  call s:round('tab panel', 24, 90, ['if exists("+showtabpanel") | set showtabpanel=2 | endif'], [2027, 'ja'], '')

  if !s:skip('jump to a line elsewhere')
    let s:buf = s:start(24, 90, [s:edit])
    call s:type(s:buf, ":Nenga 2027 ja\r", 300)
    call s:type(s:buf, ":tabprevious | 150\r", 400)
    let s:got = s:eval(s:buf, '[line("."), tabpagenr("$"), exists("#nenga_card#WinEnter")]')
    call s:ok(s:got == [150, 1, 0], 'the cursor stays where it went: ' . string(s:got))
    call s:stop(s:buf)
  endif

  if !s:skip('suspended')
    " A shell with job control, which Vim gives the terminal back to.
    let s:script = tempname()
    " Without the other screen, since leaving that one shows the cursor in some terminals.
    call writefile(['set encoding=utf-8 rtp^=' . s:root, 'runtime plugin/nenga.vim', s:fast] + (s:nvim ? [] : ['set t_ti= t_te=']), s:script)
    let s:buf = term_start(['env', '-u', 'VIM', '-u', 'VIMRUNTIME', 'bash', '--norc', '--noprofile', '-i'], {'hidden': 1, 'term_rows': 24, 'term_cols': 90,
          \ 'env': {'TERM': 'xterm-256color', 'LC_ALL': 'en_US.UTF-8', 'PS1': '$ ', 'HISTFILE': ''}, 'exit_cb': {-> 0}})
    call s:wait(s:buf, 400)
    call s:type(s:buf, s:editor . (s:nvim ? ' -u NONE' : ' -Nu NONE') . ' -i NONE -n -S ' . s:script . "\r", 800)
    call s:type(s:buf, ":Nenga 2027 ja\r", 300)
    call s:type(s:buf, 'q', 300)
    call s:type(s:buf, ":Nenga 2027 ja\r", 300)
    call s:type(s:buf, '>', 300)
    if !s:nvim
      call s:ok(!term_getcursor(s:buf)[2].visible, 'no cursor on the card')
    endif
    call s:type(s:buf, "\<C-z>", 600)
    call s:ok(term_getcursor(s:buf)[2].visible, 'the shell has a cursor')
    call s:type(s:buf, "fg\r", 800)
    if !s:nvim
      call s:ok(!term_getcursor(s:buf)[2].visible, 'no cursor on the card again')
    endif
    call s:type(s:buf, 'q', 300)
    call s:ok(term_getcursor(s:buf)[2].visible, 'a cursor after the card')
    call s:type(s:buf, ":Nenga 2027 ja\r", 300)
    call s:type(s:buf, '>', 300)
    call system('kill ' . s:eval(s:buf, 'getpid()'))
    call s:wait(s:buf, 600)
    call s:ok(term_getcursor(s:buf)[2].visible, 'a cursor when it was killed')
    call s:type(s:buf, "exit\r", 100)
    if term_getstatus(s:buf) =~# 'running'
      call job_stop(term_getjob(s:buf), 'kill')
    endif
    execute 'bwipeout!' s:buf
  endif

  if !s:skip('resized')
    let s:buf = s:start(24, 90, [])
    call s:type(s:buf, ":Nenga 2027 ja\r", 300)
    call term_setsize(s:buf, 30, 120)
    call s:wait(s:buf, 500)
    call s:check_card(s:buf, [2027, 'ja'], '')
    call term_setsize(s:buf, 24, 60)
    call s:wait(s:buf, 500)
    call s:ok(join(s:screen(s:buf)) =~# '74', 'says how many columns it needs')
    call term_setsize(s:buf, 22, 78)
    call s:wait(s:buf, 500)
    call s:check_card(s:buf, [2027, 'ja'], '')
    call s:type(s:buf, 'q', 200)
    call s:ok(s:eval(s:buf, '[tabpagenr("$"), winnr("$")]') == [1, 1], 'closed')
    call s:stop(s:buf)
  endif

  if !s:skip('another file in the card')
    let s:buf = s:start(24, 90, ['set number ruler'])
    call s:type(s:buf, ":Nenga 2027 ja\r", 300)
    call s:type(s:buf, ':edit ' . s:file . "\r", 400)
    let s:got = s:eval(s:buf, '[tabpagenr("$"), winnr("$"), &number, &fillchars =~# "eob: ", &ruler, len(getmatches()), line("$")]')
    call s:ok(s:got == [2, 1, 1, 0, 1, 0, 200], 'an ordinary window is left: ' . string(s:got))
    call s:stop(s:buf)
  endif

  if !s:skip('help over the card')
    let s:buf = s:start(24, 90, ['set number ruler'])
    call s:type(s:buf, ":Nenga 2027 ja\r", 300)
    call s:type(s:buf, ":help\r", 400)
    let s:got = s:eval(s:buf, '[tabpagenr("$"), winnr("$"), &buftype, &ruler, exists("#nenga_card#WinEnter")]')
    call s:ok(s:got == [2, 1, 'help', 1, 0], 'only the help window is left: ' . string(s:got))
    call s:stop(s:buf)
  endif

  call s:letter('plain', [], [2027, 'ja'], '')
  call s:letter('plain', [], [2027, 'en'], '')
  call s:letter('message', [], [2028, 'ja'], "山田様\n今年もよろしくお願いします 🐑")
  call s:letter('message', [], [2027, 'en'], "To Zoé \U1F411\nSee you in spring")
  call s:letter('ambiwidth', ['set ambiwidth=double'], [2027, 'ja'], "“山田様” — ○\n今年も…よろしく")
  call s:no_letter()

  if !s:skip('too small')
    let s:buf = s:start(12, 60, [])
    call s:type(s:buf, ":Nenga 2027 ja\r", 300)
    call s:ok(join(s:screen(s:buf)) =~# 'nenga: needs 74x\d\+, this is 60x12', 'says so: ' . join(s:screen(s:buf)))
    call s:ok(s:eval(s:buf, 'tabpagenr("$")') == 1, 'opens nothing')
    call s:stop(s:buf)
  endif
catch
  call add(s:failed, s:name . ': ' . v:exception . ' ' . v:throwpoint)
endtry

call writefile(s:failed + [printf('%s: %d checks, %d failed', s:editor, s:count, len(s:failed))], '/dev/stdout', 'a')
if empty(s:failed)
  qall!
endif
cquit!
