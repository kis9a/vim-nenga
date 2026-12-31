scriptencoding utf-8
" What needs no real screen.  The screen itself is in screen.vim.
let s:suite = themis#suite('ui')
let s:assert = themis#helper('assert')

function! s:suite.before_each() abort
  call NengaTestReset()
  set columns=120 lines=40
endfunction

function! s:suite.after_each() abort
  call nenga#close()
  set columns=80 lines=24
endfunction

function! s:opens(args) abort
  silent let l:r = call('nenga#open', a:args)
  return l:r.ok
endfunction

function! s:suite.only_the_width_changes() abort
  call s:assert.true(nenga#open(2027, 'ja').ok)
  let l:line = getline(1, '$')
  let l:tick = b:changedtick
  call s:assert.equals(len(l:line), 1)
  let l:widths = {}
  let l:start = reltime()
  while reltimefloat(reltime(l:start)) < 3.0
    sleep 100m
    let l:widths[winwidth(0)] = 1
  endwhile
  normal >
  normal <
  call s:assert.true(len(l:widths) > 1, string(l:widths))
  call s:assert.equals(getline(1, '$'), l:line)
  call s:assert.equals(b:changedtick, l:tick)
endfunction

function! s:suite.arguments() abort
  for l:args in [[], ['2030'], ['en'], ['ja', '2030'], ['2030', 'EN'], [1], ['9999']]
    let l:r = call('nenga#open', l:args)
    call s:assert.true(l:r.ok, string(l:args) . l:r.error)
    call nenga#close()
  endfor
  for l:args in [['0'], ['10000'], ['-1'], ['fr'], ['2030', '2031'], ['ja', 'en'], ['x|y'], ['2030', 'ja', 'z']]
    call s:assert.false(s:opens(l:args), string(l:args))
    call s:assert.equals(tabpagenr('$'), 1)
  endfor
endfunction

function! s:suite.settings() abort
  let g:nenga_lang = 'en'
  let g:nenga_message = 'hello there'
  call nenga#open()
  call s:assert.match(getline(1), 'Year of the Sheep.*hello there')
  let g:nenga_lang = 'ja'
  call nenga#open()
  call s:assert.match(getline(1), '謹.*hello there')
  call s:assert.equals(tabpagenr('$'), 2)
endfunction

function! s:suite.wrong_settings_warn_and_are_ignored() abort
  let g:nenga_lang = 'fr'
  let g:nenga_message = ['x']
  let g:nenga_era = 'x'
  let g:nenga_animals = {'cat': 'x'}
  let l:out = execute('call nenga#open(2027, "ja")')
  call nenga#close()
  let l:out .= execute('call nenga#open(2027)')
  for l:name in ['lang', 'message', 'era', 'animals']
    call s:assert.match(l:out, 'g:nenga_' . l:name)
  endfor
  call s:assert.equals(tabpagenr('$'), 2)
endfunction

function! s:suite.nothing_is_left() abort
  let l:before = [execute('set all'), &g:statusline, winlayout(), win_getid(), len(getbufinfo())]
  call nenga#open(2027, 'en')
  call s:assert.equals(exists('#nenga_card#WinEnter'), 1)
  call nenga#close()
  call s:assert.equals([execute('set all'), &g:statusline, winlayout(), win_getid(), len(getbufinfo())], l:before)
  call s:assert.equals(exists('#nenga_card#WinEnter'), 0)
  call nenga#close()
endfunction

" A copy of the card in a second window is not left behind.
function! s:suite.split_card() abort
  let l:before = [winlayout(), win_getid(), len(getbufinfo())]
  for l:how in ['split', 'vsplit', 'tab split', 'split | wincmd p', 'wincmd T']
    for l:close in ['normal q', 'sleep 50m']
      call nenga#open(2027, 'ja')
      let l:buffer = bufnr('%')
      execute l:how
      execute l:close
      call nenga#close()
      call s:assert.false(bufexists(l:buffer), l:how)
      call s:assert.equals(tabpagenr('$'), 1, l:how)
      call s:assert.equals([winlayout(), win_getid(), len(getbufinfo())], l:before, l:how)
    endfor
  endfor
endfunction

function! s:suite.only_tab_left() abort
  set number
  try
    call nenga#open(2027, 'ja')
    let l:buffer = bufnr('%')
    tabonly
    normal q
    call s:assert.false(bufexists(l:buffer))
    call s:assert.equals([tabpagenr('$'), winnr('$'), len(getmatches()), &modifiable, &buftype], [1, 1, 0, 1, ''])
    call s:assert.equals([&number, &l:statusline, &l:fillchars, &l:showbreak, &undolevels], [1, &g:statusline, &g:fillchars, &g:showbreak, &g:undolevels])
    if has('nvim')
      call s:assert.equals(&winhighlight, '')
    else
      call s:assert.equals(&wincolor, '')
    endif
  finally
    set number&
  endtry
endfunction

function! s:suite.colours_after_a_colorscheme_event() abort
  for l:name in ['VertSplit', 'NonText', 'EndOfBuffer']
    let l:before = execute('highlight ' . l:name)
    call nenga#open(2027, 'ja')
    doautocmd ColorScheme
    doautocmd ColorScheme
    call nenga#close()
    call s:assert.equals(execute('highlight ' . l:name), l:before)
  endfor
endfunction

function! s:suite.other_autocommands_stay() abort
  augroup nenga
    autocmd BufEnter *.nenga-test echo
  augroup END
  call nenga#open(2027, 'ja')
  call nenga#close()
  call s:assert.equals(exists('#nenga#BufEnter#*.nenga-test'), 1)
  autocmd! nenga
endfunction

function! s:suite.saved_for_single_width() abort
  let g:nenga_dir = tempname()
  call mkdir(g:nenga_dir)
  let g:nenga_message = "○○○\nsecond"
  let l:line = nenga#domain#card#compose(2027, 'ja', {'message': g:nenga_message, 'era': [], 'animals': {}}).line
  set ambiwidth=double
  call nenga#open(2027, 'ja')
  set ambiwidth=single
  silent normal s
  silent normal s
  call s:assert.equals(map(glob(g:nenga_dir . '/*', 1, 1), 'fnamemodify(v:val, ":t")'), ['nenga-2027.txt'])
  call s:assert.equals(readfile(g:nenga_dir . '/nenga-2027.txt')[1], l:line)
endfunction

function! s:suite.too_small() abort
  set columns=70
  call s:assert.false(s:opens([2027, 'ja']))
  call s:assert.equals(tabpagenr('$'), 1)
endfunction

function! s:suite.completion() abort
  call s:assert.equals(getcompletion('Nenga ', 'cmdline'), ['ja', 'en', '2027', '2028', '2026'])
  call s:assert.equals(getcompletion('Nenga e', 'cmdline'), ['en'])
endfunction

function! s:suite.help_has_no_duplicate_tags() abort
  let l:doc = fnamemodify(globpath(&runtimepath, 'doc/nenga.txt', 0, 1)[0], ':h')
  let l:copy = tempname()
  call mkdir(l:copy)
  for l:file in ['nenga.txt', 'nenga.jax']
    call writefile(readfile(l:doc . '/' . l:file), l:copy . '/' . l:file)
  endfor
  execute 'helptags' fnameescape(l:copy)
  call s:assert.true(filereadable(l:copy . '/tags'))
  for l:name in ['lang', 'message', 'dir', 'era', 'animals']
    call s:assert.match(join(readfile(l:copy . '/tags'), "\n"), 'g:nenga_' . l:name)
    call s:assert.match(join(readfile(l:copy . '/tags-ja'), "\n"), 'g:nenga_' . l:name)
  endfor
endfunction
