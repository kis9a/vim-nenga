scriptencoding utf-8
" The card on the screen.  It lives in a tab page of its own: the line in one
" window, ordinary windows around it as margins.  Only the width of the
" window with the line changes; the line itself never does.

let s:save_cpo = &cpoptions
set cpoptions&vim

" Everything about the open card.  Empty when there is none.
let s:card = {}

let s:PAD = 4               " most rows of paper above and below the picture
let s:SIDE = 4              " columns for the narrowest side margins
let s:SWEEP = 40            " columns to start from, beyond the right width

let s:TEXT = {
      \ 'ja': {'count': ' 1行 %d文字', 'width': '幅%4d ', 'small': '画面がたりません（%dx%d から）',
      \        'keys': '<  > 幅   Space もう一度   s 書き出す   q とじる',
      \        'saved': '書き出しました: ', 'same': '書き出してあります: ', 'write': '書き込めません: ', 'exists': 'もうたくさんあります: '},
      \ 'en': {'count': ' 1 line, %d characters', 'width': 'width%4d ', 'small': 'too small (needs %dx%d)',
      \        'keys': '<  > width   Space again   s save   q close',
      \        'saved': 'saved: ', 'same': 'already saved: ', 'write': 'cannot write: ', 'exists': 'too many already: '},
      \ }

" {group: [guifg, guibg, 256 colors fg, bg, 16 colors fg, bg]}
let s:COLORS = {
      \ 'NengaMargin':  ['#6f7a99', '#1b2238', 103, 235, 'Grey', 'Black'],
      \ 'NengaPaper':   ['#2a2d36', '#f4efe4', 236, 255, 'Black', 'White'],
      \ 'NengaMessage': ['#2a2d36', '#f4efe4', 236, 255, 'Black', 'White'],
      \ 'NengaSmall':   ['#7d7464', '#f4efe4', 243, 255, 'DarkGrey', 'White'],
      \ 'NengaAccent':  ['#c8372d', '#f4efe4', 160, 255, 'DarkRed', 'White'],
      \ }

" Global options while the card is open.  Restored in the reverse order,
" because 'winminheight' may not be larger than 'winheight'.
let s:OPTIONS = [
      \ ['equalalways', 0], ['winminwidth', 1], ['winminheight', 1], ['winwidth', 1], ['winheight', 1],
      \ ['ruler', 0], ['showcmd', 0], ['display', 'lastline'], ['tabline', '%#NengaMargin# '],
      \ ]

" ---------------------------------------------------------------- open, close

" {folder} is where the s key writes to.
function! nenga#ui#card#open(card, folder) abort
  if getcmdwintype() !=# ''
    return {'ok': 0, 'error': 'close the command-line window first'}
  endif
  call nenga#ui#card#close()
  let l:columns = a:card.width + s:SIDE
  let l:lines = s:rows_needed(a:card)
  if &columns < l:columns || &lines < l:lines
    return {'ok': 0, 'error': printf('needs %dx%d, this is %dx%d', l:columns, l:lines, &columns, &lines)}
  endif
  let s:card = extend(copy(a:card), {
        \ 'origin': win_getid(), 'last_tab': s:last_tab(), 'screen': [&columns, &lines],
        \ 'layout': s:remember(), 'ambiwidth': &ambiwidth, 'options': [], 'groups': [],
        \ 'folder': a:folder, 'main': 0, 'buffer': -1, 'panes': [], 'left': 0, 'timer': 0, 'check': 0, 'steps': []})
  try
    noautocmd tabnew
    let s:card.main = win_getid()
    let s:card.buffer = bufnr('%')
    call s:borrow()       " in the new tab page: 'cmdheight' and 'winbar' act on it
    call s:dress('NengaPaper')
    call setline(1, a:card.line)
    setlocal nomodifiable nomodified
    call s:colour_line()
    call s:keys()
    call s:arrange()
    call s:listen()
  catch
    let l:error = v:exception
    call nenga#ui#card#close()
    return {'ok': 0, 'error': l:error}
  endtry
  call s:replay()
  return {'ok': 1, 'error': ''}
endfunction

function! nenga#ui#card#close() abort
  " No other window can be closed from the command-line window.
  if empty(s:card) || getcmdwintype() !=# ''
    return
  endif
  let l:card = s:card
  let s:card = {}
  augroup nenga_card
    autocmd!
  augroup END
  call timer_stop(l:card.timer)
  call timer_stop(l:card.check)
  let l:ours = s:shows(l:card.main, l:card.buffer)
  " Stay where the user went, if they left the card for another window.
  let l:back = index(l:card.panes, win_getid()) >= 0 || bufnr('%') == l:card.buffer
  call s:close_panes(l:card)
  " Before the last window goes: with 'equalalways' and the like back in
  " place, returning to the other windows does not move them.
  call s:give_back(l:card)
  " All windows with the card: it may have been split.
  for l:win in win_findbuf(l:card.buffer)
    call s:close_window(l:win)
  endfor
  if !l:ours && win_id2tabwin(l:card.main) != [0, 0]    " it shows another file now
    for l:id in l:card.matches
      call win_execute(l:card.main, 'call matchdelete(' . l:id . ')', 'silent!')
    endfor
  endif
  if l:back
    if l:card.last_tab > 0 && l:card.last_tab <= tabpagenr('$')
      execute 'noautocmd tabnext' l:card.last_tab
    endif
    noautocmd call win_gotoid(l:card.origin)
  endif
  if l:card.screen == [&columns, &lines]
    call s:recall(l:card.layout, l:back ? 0 : win_getid())
  endif
  echo ''
  redraw!
endfunction

function! s:close_window(win) abort
  " Floating windows of Neovim do not count.
  if tabpagenr('$') > 1 || len(filter(range(1, winnr('$')), 'win_gettype(v:val) !=# "popup"')) > 1
    noautocmd call win_execute(a:win, 'close!')
    return
  endif
  " Nothing else is left.  Keep the window, but not what s:dress() did to it.
  noautocmd call win_execute(a:win, 'enew!')
  call win_execute(a:win, 'call clearmatches()')
  for l:name in s:WINDOW_OPTIONS
    if exists('+' . l:name)
      noautocmd call win_execute(a:win, 'setlocal ' . l:name . '<')
    endif
  endfor
endfunction

function! s:last_tab() abort
  return tabpagenr('#') == tabpagenr() ? 0 : tabpagenr('#')
endfunction

function! s:shows(win, buffer) abort
  return win_id2tabwin(a:win) != [0, 0] && winbufnr(a:win) == a:buffer
endfunction

function! s:close_panes(card) abort
  for l:win in a:card.panes
    if win_id2tabwin(l:win) != [0, 0]
      call s:close_window(l:win)
    endif
  endfor
  let a:card.panes = []
endfunction

" ------------------------------------------- the screen before, and after it

" The sizes and views of all windows in all tab pages.
function! s:remember() abort
  let l:tabs = []
  for l:tab in gettabinfo()
    let l:views = map(copy(l:tab.windows), '[v:val, winbufnr(v:val), eval(s:ask(v:val, "winsaveview()"))]')
    call add(l:tabs, {'layout': winlayout(l:tab.tabnr), 'views': l:views,
          \ 'sizes': eval(s:ask(l:tab.windows[0], 'string(winrestcmd())'))})
  endfor
  return l:tabs
endfunction

function! s:ask(win, expression) abort
  return win_execute(a:win, 'echon ' . a:expression, 'silent')
endfunction

" {here}: the window the user went to, or 0.  If the cursor has moved there,
" it stays.
function! s:recall(tabs, here) abort
  for l:tab in a:tabs
    let l:win = l:tab.views[0][0]
    let l:tabnr = win_id2tabwin(l:win)[0]
    if l:tabnr == 0 || winlayout(l:tabnr) != l:tab.layout
      continue
    endif
    noautocmd call win_execute(l:win, l:tab.sizes, 'silent!')
    for [l:id, l:buffer, l:view] in l:tab.views
      let l:moved = l:id == a:here && [line('.'), col('.') - 1] != [l:view.lnum, l:view.col]
      if winbufnr(l:id) == l:buffer && !l:moved
        noautocmd call win_execute(l:id, 'call winrestview(' . string(l:view) . ')')
      endif
    endfor
  endfor
endfunction

" Set the global options and colors, and keep the old ones.
function! s:borrow() abort
  for [l:name, l:value] in s:OPTIONS
    call s:set(l:name, l:value)
  endfor
  if &cmdheight == 0 && has('nvim')
    call s:set('cmdheight', 1)
  elseif &cmdheight == 0
    set cmdheight=1        " Vim 9.0.0000 gives a new tab page this wrong value
  endif
  " Vim 9.0.0000 changes the global value along with the local one.
  call s:set('fillchars', &g:fillchars)
  if &laststatus == 3
    call s:set('laststatus', 2)
  endif
  if exists('+showtabpanel') && &showtabpanel > 0      " takes columns from the windows
    call s:set('showtabpanel', 0)
  endif
  if exists('&winbar') && &g:winbar !=# ''
    call s:set('winbar', '')
  endif
  if !has('nvim')
    call s:set('t_ve', '')
  endif
  if has('nvim') || has('gui_running')
    call s:set('guicursor', 'a:block-NengaHidden')
  endif
  call s:colours()
endfunction

function! s:set(name, value) abort
  call insert(s:card.options, [a:name, eval('&g:' . a:name)])
  call s:put(a:name, a:value)
endfunction

function! s:put(name, value) abort
  execute 'let &g:' . a:name . ' = a:value'
endfunction

function! s:give_back(card) abort
  for [l:name, l:value] in a:card.options
    call s:put(l:name, l:value)
  endfor
  let a:card.options = []
  if !empty(a:card.groups)
    call hlset(a:card.groups)
    let a:card.groups = []
  endif
endfunction

function! s:colours() abort
  for [l:group, l:c] in items(s:COLORS)
    execute printf('highlight default %s guifg=%s guibg=%s ctermfg=%s ctermbg=%s', l:group, l:c[0], l:c[1],
          \ &t_Co >= 256 || has('nvim') ? l:c[2] : l:c[4], &t_Co >= 256 || has('nvim') ? l:c[3] : l:c[5])
  endfor
  if has('nvim')
    highlight default NengaHidden gui=reverse blend=100
  else
    highlight default link NengaHidden NengaPaper
  endif
  if !has('nvim')
    " Vim 9.0 has no 'winhighlight' to color these per window.  A color scheme loaded while
    " the card is open comes through here again, and its colors are kept.
    let l:kept = s:card.groups
    let s:card.groups = []
    for l:name in ['VertSplit', 'EndOfBuffer', 'NonText']
      let l:now = hlget(l:name)[0]
      if get(l:now, 'linksto', '') ==# 'NengaPaper'      " still ours: not changed
        call extend(s:card.groups, filter(copy(l:kept), 'v:val.name ==# l:name'))
      else
        call add(s:card.groups, extend({'force': 1}, l:now))
      endif
      call hlset([{'name': l:name, 'force': 1, 'linksto': 'NengaPaper'}])
    endfor
  endif
endfunction

" ---------------------------------------------------------------- the windows

" The window options below, to undo them if the window has to stay.
let s:WINDOW_OPTIONS = ['number', 'relativenumber', 'list', 'cursorline', 'cursorcolumn', 'spell',
      \ 'foldcolumn', 'signcolumn', 'colorcolumn', 'foldenable', 'conceallevel',
      \ 'wrap', 'linebreak', 'breakindent', 'showbreak', 'scrolloff', 'sidescrolloff',
      \ 'scrollbind', 'cursorbind', 'diff', 'winfixwidth', 'winfixheight', 'rightleft',
      \ 'statuscolumn', 'fillchars', 'statusline', 'winhighlight', 'wincolor']

function! s:dress(group) abort
  setlocal buftype=nofile bufhidden=wipe noswapfile nobuflisted undolevels=-1
  setlocal nonumber norelativenumber nolist nocursorline nocursorcolumn nospell
  setlocal foldcolumn=0 signcolumn=no colorcolumn= nofoldenable conceallevel=0
  setlocal wrap nolinebreak nobreakindent showbreak=NONE scrolloff=0 sidescrolloff=0
  setlocal noscrollbind nocursorbind nodiff nowinfixwidth nowinfixheight
  if exists('+rightleft')
    setlocal norightleft
  endif
  if exists('+statuscolumn')
    setlocal statuscolumn=
  endif
  let &l:fillchars = 'vert: ,eob: ,stl: ,stlnc: '
  try
    let &l:fillchars .= ',lastline: '
  catch /^Vim\%((\a\+)\)\=:E474/
    " an older Vim; shows '@' at the end of a cut line
  endtry
  let &l:statusline = '%#' . a:group . '# '
  if has('nvim')
    " The status lines set their own color; StatusLine is for the corner where
    " one meets a separator, which is the edge of the paper.  StatusLineNC has
    " to differ, or Neovim 0.9 fills the status line with '^'.
    let &l:winhighlight = join(map(['Normal', 'NormalNC', 'EndOfBuffer', 'NonText'], 'v:val . ":" . a:group')
          \ + map(['WinSeparator', 'VertSplit', 'StatusLine'], 'v:val . ":NengaPaper"')
          \ + ['StatusLineNC:NengaSmall'], ',')
  else
    let &l:wincolor = a:group
  endif
endfunction

" Open a margin next to the window with the line, and come back.
function! s:pane(command, group) abort
  execute 'noautocmd' a:command
  let l:win = win_getid()
  call add(s:card.panes, l:win)
  call s:dress(a:group)
  " Real lines, because EndOfBuffer has the color of the paper in Vim.
  call setline(1, repeat([''], &lines))
  noautocmd call win_gotoid(s:card.main)
  return l:win
endfunction

" Rows of the screen around the windows: tab line, command line, and the last
" status line if there is one.
function! s:rows_needed(card) abort
  let l:tabline = &showtabline > 0
  let l:status = &laststatus > 0
  return a:card.rows + 2 + l:tabline + l:status + max([&cmdheight, 1])
endfunction

" Share out the rows, top to bottom: margin, paper, picture, paper, margin.
function! s:arrange() abort
  call s:close_panes(s:card)
  let l:spare = &lines - s:rows_needed(s:card)
  if &columns < s:card.width + s:SIDE || l:spare < 0
    let s:card.fits = 0
    if &laststatus != 2          " the window is alone now
      call s:set('laststatus', 2)
    endif
    let &l:statusline = '%#NengaSmall# ' . printf(s:TEXT[s:card.lang].small, s:card.width + s:SIDE, s:rows_needed(s:card))
    return
  endif
  let s:card.fits = 1
  let l:text = s:TEXT[s:card.lang]
  let &l:statusline = '%#NengaSmall# ' . printf(l:text.count, strchars(s:card.line, 1))
        \ . '%=%{printf("' . l:text.width . '", winwidth(0))} '
  " One row of a window above goes to its status line, so 0 or at least 2.
  let l:above = l:spare < 2 ? 0 : max([2, min([s:PAD, (l:spare + 1) / 3])])
  let l:below = min([s:PAD, (l:spare - l:above) / 2])
  let l:rest = l:spare - l:above - l:below
  let l:top = l:rest / 2 < 2 ? 0 : l:rest / 2
  if l:top > 0
    call s:pane('topleft ' . (l:top - 1) . 'new', 'NengaMargin')
  endif
  call s:pane('botright ' . (l:rest - l:top + 1) . 'new', 'NengaMargin')
  let s:card.left = s:pane('leftabove vertical 1new', 'NengaMargin')
  call s:pane('rightbelow vertical 1new', 'NengaMargin')
  if l:above > 0
    call s:pane('leftabove ' . (l:above - 1) . 'new', 'NengaPaper')
  endif
endfunction

function! s:colour_line() abort
  " A match is drawn over 'hlsearch' only if its priority is above 0.
  let s:card.matches = [matchadd('NengaPaper', '.', 1)]
  let l:places = {}
  for [l:group, l:column, l:length] in s:card.marks
    let l:places[l:group] = add(get(l:places, l:group, []), [1, l:column, l:length])
  endfor
  for [l:group, l:all] in items(l:places)
    while !empty(l:all)      " at most 8 at a time in older versions
      call add(s:card.matches, matchaddpos(l:group, remove(l:all, 0, min([7, len(l:all) - 1])), 10))
    endwhile
  endfor
endfunction

function! s:keys() abort
  nnoremap <buffer> <nowait> <silent> q <Cmd>call nenga#ui#card#close()<CR>
  nnoremap <buffer> <nowait> <silent> <Space> <Cmd>call <SID>replay()<CR>
  nnoremap <buffer> <nowait> <silent> s <Cmd>call <SID>save()<CR>
  nnoremap <buffer> <nowait> <silent> < <Cmd>call <SID>nudge(-2)<CR>
  nnoremap <buffer> <nowait> <silent> > <Cmd>call <SID>nudge(2)<CR>
endfunction

" ------------------------------------------------------------------ the width

function! s:resize(width) abort
  " The left margin moves two columns at a time.  With one, only half of a
  " full-width character is overwritten, and some terminals shift the row.
  let l:margin = (&columns - a:width - 2) / 2
  noautocmd call win_execute(s:card.left, 'vertical resize ' . (l:margin - (l:margin + 1) % 2))
  noautocmd call win_execute(s:card.main, 'vertical resize ' . a:width)
  redraw
  let l:text = ':vertical resize ' . a:width
  let l:keys = s:TEXT[s:card.lang].keys
  let l:gap = &columns - strwidth(l:text . l:keys) - 4
  echo ' ' . l:text . (empty(s:card.steps) && l:gap > 1 ? repeat(' ', l:gap) . l:keys : '')
endfunction

function! s:widest() abort
  let l:most = min([&columns - s:SIDE, s:card.width + s:SWEEP])
  return l:most - l:most % 2
endfunction

" [width, milliseconds until the next], from wide to narrow, slower near the
" end, one step too far, and back.  Without room for that, narrow to wide.
function! s:plan() abort
  let l:width = s:card.width
  let l:by = s:widest() - l:width >= 16 ? -2 : 2
  let l:from = l:by < 0 ? s:widest() : l:width - 24
  let l:steps = []
  for l:now in range(l:from, l:width + l:by, l:by)
    let l:rest = (l:width - l:now) / l:by
    call add(l:steps, [l:now, l:rest > 12 ? 230 : l:rest > 4 ? 360 : l:rest > 0 ? 480 : 700])
  endfor
  let l:steps[0][1] = 1200
  let l:steps[-1][1] = 800
  return add(l:steps, [l:width, 0])
endfunction

function! s:replay() abort
  if s:gone()
    return
  endif
  call timer_stop(s:card.timer)
  if s:card.fits
    let s:card.steps = s:plan()
    call s:tick(0)
  endif
endfunction

function! s:tick(timer) abort
  if empty(s:card) || empty(s:card.steps)
    return
  endif
  let l:wait = 100
  if s:idle()
    let [l:width, l:wait] = remove(s:card.steps, 0)
    call s:resize(l:width)
  endif
  if !empty(s:card.steps)
    let s:card.timer = timer_start(l:wait, function('s:tick'))
  endif
endfunction

" Not while something is being typed.
function! s:idle() abort
  return mode(1) =~# '^n' && getcmdwintype() ==# '' && win_getid() == s:card.main
endfunction

" The keys belong to the buffer, which can outlive the card for a moment.
function! s:gone() abort
  return empty(s:card) || bufnr('%') != s:card.buffer
endfunction

function! s:nudge(by) abort
  if s:gone()
    return
  endif
  call timer_stop(s:card.timer)
  let s:card.steps = []
  if s:card.fits
    call s:resize(max([20, min([s:widest(), winwidth(0) + a:by])]))
  endif
endfunction

" ------------------------------------------------------------------- the file

" Write the card to a file for someone else, and say where it is.
function! s:save() abort
  if s:gone()
    return
  endif
  call timer_stop(s:card.timer)
  let s:card.steps = []
  if s:card.fits
    call s:resize(s:card.width)
  endif
  let l:lines = nenga#domain#card#letter(s:plain_card())
  let l:r = nenga#storage#file#create(s:card.folder, 'nenga-' . s:card.year, l:lines)
  let l:text = s:TEXT[s:card.lang][!l:r.ok ? l:r.error : l:r.new ? 'saved' : 'same']
  let l:path = fnamemodify(l:r.path, ':~')
  if strwidth(l:text . l:path) > &columns - 2      " no hit-enter prompt
    let l:path = fnamemodify(l:path, ':t')
  endif
  redraw                      " a second message would need a second row
  execute 'echohl' l:r.ok ? 'None' : 'WarningMsg'
  echo ' ' . l:text . l:path
  echohl None
endfunction

" The card as "vim --clean" will measure it.  If 'ambiwidth' was double when it
" was made, a message with '…' is padded for another width.
function! s:plain_card() abort
  if s:card.ambiwidth ==# 'single'
    return s:card
  endif
  let l:ambiwidth = &ambiwidth
  try
    noautocmd set ambiwidth=single
    return nenga#domain#card#compose(s:card.year, s:card.lang, s:card.opts)
  finally
    noautocmd let &ambiwidth = l:ambiwidth
  endtry
endfunction

" ------------------------------------------------------------------ the events

" Global, but only while the card is open: leaving it, in any way, closes it.
function! s:listen() abort
  augroup nenga_card
    autocmd!
    autocmd WinEnter,BufEnter,TabEnter * call s:check_soon()
    if exists('##WinClosed')
      autocmd WinClosed * call s:check_soon()
    endif
    autocmd VimResized * call s:check(0)
    autocmd ColorScheme * call s:colours()
    if !has('nvim') && !has('gui_running')
      autocmd VimLeavePre * call s:cursor(1)      " for when Vim is killed
    endif
    autocmd VimLeavePre * call s:give_back(s:card)
    if !has('nvim') && exists('##VimSuspend')
      autocmd VimSuspend * call s:cursor(1)
      autocmd VimResume * call s:cursor(0)
    endif
  augroup END
endfunction

" Show the cursor in the shell when Vim is suspended (Ctrl-Z) or gone.
function! s:cursor(on) abort
  for [l:name, l:value] in s:card.options
    if l:name ==# 't_ve'
      call s:put('t_ve', a:on ? l:value : '')
      if a:on
        call echoraw(l:value)
      endif
    endif
  endfor
endfunction

function! s:check_soon() abort
  call timer_stop(s:card.check)
  let s:card.check = timer_start(0, function('s:check'))
endfunction

function! s:check(timer) abort
  if empty(s:card) || getcmdwintype() !=# ''
    return
  endif
  let l:whole = s:shows(s:card.main, s:card.buffer)
        \ && empty(filter(copy(s:card.panes), 'win_id2win(v:val) == 0'))
        \ && len(win_findbuf(s:card.buffer)) == 1
  if l:whole && index(s:card.panes, win_getid()) >= 0
    noautocmd call win_gotoid(s:card.main)
  endif
  if !l:whole || win_getid() != s:card.main
    call nenga#ui#card#close()
  elseif get(s:card, 'size', s:card.screen) != [&columns, &lines]
    let s:card.size = [&columns, &lines]
    call timer_stop(s:card.timer)
    let s:card.steps = []
    call s:arrange()
    if s:card.fits
      call s:resize(s:card.width)
    endif
  endif
endfunction

let &cpoptions = s:save_cpo
unlet s:save_cpo
