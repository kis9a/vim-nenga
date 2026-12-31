scriptencoding utf-8
" Public API: reads the arguments and the g: variables, reports errors.

let s:save_cpo = &cpoptions
set cpoptions&vim

" Open a card.  Arguments, in any order: a year (1-9999), 'ja' or 'en'.
" Returns {'ok': 0 or 1, 'error': message}.
function! nenga#open(...) abort
  let l:r = s:open(a:000)
  if !l:r.ok
    call s:warn(l:r.error)
  endif
  return l:r
endfunction

" Close the card, if there is one, and put everything back.
function! nenga#close() abort
  call nenga#ui#card#close()
endfunction

function! nenga#complete(lead, line, pos) abort
  let l:year = nenga#domain#year#coming(s:now())
  let l:all = ['ja', 'en', string(l:year), string(l:year + 1), string(l:year - 1)]
  return filter(l:all, 'stridx(v:val, a:lead) == 0')
endfunction

function! s:open(args) abort
  if &encoding !=# 'utf-8'
    return s:fail("needs 'encoding' to be utf-8")
  endif
  if !has('timers') || !exists('*win_execute') || (!has('nvim') && !exists('*hlset'))
    return s:fail('needs Vim 9.0 or Neovim 0.9')
  endif
  let l:year = 0
  let l:lang = ''
  for l:arg in map(copy(a:args), 'v:val . ""')
    if l:arg =~# '^\d\{1,4}$' && str2nr(l:arg, 10) > 0 && l:year == 0
      let l:year = str2nr(l:arg, 10)
    elseif l:arg =~? '^\(ja\|en\)$' && l:lang ==# ''
      let l:lang = tolower(l:arg)
    else
      return s:fail('use :Nenga [year 1-9999] [ja|en]')
    endif
  endfor
  let l:card = nenga#domain#card#compose(
        \ l:year > 0 ? l:year : nenga#domain#year#coming(s:now()),
        \ l:lang !=# '' ? l:lang : s:language(),
        \ {'message': s:message(), 'era': s:era(), 'animals': s:animals()})
  return nenga#ui#card#open(l:card, s:folder())
endfunction

function! s:fail(error) abort
  return {'ok': 0, 'error': a:error}
endfunction

function! s:warn(text) abort
  echohl WarningMsg
  echomsg 'nenga: ' . a:text
  echohl None
endfunction

" g:nenga_test is for the tests of this plugin.
function! s:now() abort
  return get(get(g:, 'nenga_test', {}), 'now', localtime())
endfunction

function! s:language() abort
  let l:lang = get(g:, 'nenga_lang', '')
  if type(l:lang) == v:t_string && l:lang =~# '^\(ja\|en\)$'
    return l:lang
  elseif l:lang isnot# ''
    call s:warn("g:nenga_lang must be 'ja' or 'en'")
  endif
  return v:lang =~? '^ja' ? 'ja' : 'en'
endfunction

function! s:message() abort
  let l:message = get(g:, 'nenga_message', '')
  if type(l:message) == v:t_string
    return l:message
  endif
  call s:warn('g:nenga_message must be a string')
  return ''
endfunction

" Where the s key writes the file: the current folder, unless told otherwise.
function! s:folder() abort
  let l:dir = get(g:, 'nenga_dir', '')
  if type(l:dir) != v:t_string
    call s:warn('g:nenga_dir must be a string')
    let l:dir = ''
  endif
  return l:dir ==# '' ? getcwd() : fnamemodify(l:dir, ':p')
endfunction

function! s:era() abort
  let l:era = get(g:, 'nenga_era', [])
  if type(l:era) == v:t_list && (empty(l:era) || nenga#domain#year#is_era(l:era))
    return l:era
  endif
  call s:warn("g:nenga_era must be like ['name', first year]")
  return []
endfunction

function! s:animals() abort
  let l:animals = get(g:, 'nenga_animals', {})
  if type(l:animals) == v:t_dict && nenga#domain#year#are_animals(l:animals)
    return l:animals
  endif
  call s:warn("g:nenga_animals must be like {'sheep': 'goat', '未': '羊'}")
  return {}
endfunction

let &cpoptions = s:save_cpo
unlet s:save_cpo
