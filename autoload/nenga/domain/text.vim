scriptencoding utf-8
" Pure text rules: make a message safe to draw, and cut it to fit.
" Works on code points, because Vim and Neovim group characters differently.

let s:save_cpo = &cpoptions
set cpoptions&vim

let s:LIMIT = 1000      " code points of a message that are looked at
let s:MARKS = 4         " zero-width code points kept after one character
let s:MORE = '...'      " not '…', which is one or two cells wide

" Dropped: joiners, variation selectors and skin tones (terminals disagree on
" the width of the emoji they make), direction marks and other invisible ones.
let s:DROP = [[0xAD, 0xAD], [0x200B, 0x200F], [0x202A, 0x202E], [0x2060, 0x206F],
      \ [0xD800, 0xDFFF], [0xFE00, 0xFE0F], [0xFEFF, 0xFEFF],
      \ [0x1F3FB, 0x1F3FF], [0xE0000, 0xE0FFF], [0x110000, 0x7FFFFFFF]]

" Control characters become spaces, runs of spaces become one.
function! nenga#domain#text#sanitize(text) abort
  let l:out = []
  let l:marks = s:MARKS      " a mark needs a character before it
  for l:code in str2list(a:text, 1)[: s:LIMIT - 1]
    if l:code < 0x20 || (l:code >= 0x7F && l:code <= 0x9F) || l:code == 0x2028 || l:code == 0x2029
      let l:code = 0x20
    endif
    if s:dropped(l:code)
      continue
    elseif l:code == 0x20
      let l:marks = s:MARKS
      if empty(l:out) || l:out[-1] == 0x20
        continue
      endif
    elseif strwidth('a' . nr2char(l:code, 1)) == 1      " no width of its own
      let l:marks += 1
      if l:marks > s:MARKS
        continue
      endif
    else
      let l:marks = 0
    endif
    call add(l:out, l:code)
  endfor
  if !empty(l:out) && l:out[-1] == 0x20
    call remove(l:out, -1)
  endif
  return list2str(l:out, 1)
endfunction

function! s:dropped(code) abort
  for [l:first, l:last] in s:DROP
    if a:code >= l:first && a:code <= l:last
      return 1
    endif
  endfor
  return 0
endfunction

" Break a message into at most {rows} rows of at most {width} cells.
" The last row ends in '...' when something had to go.
function! nenga#domain#text#fit(text, width, rows) abort
  let l:parts = map(split(a:text, "\n"), 'nenga#domain#text#sanitize(v:val)')
  let l:queue = filter(l:parts, 'v:val !=# ""')
  let l:out = []
  while !empty(l:queue)
    let l:text = remove(l:queue, 0)
    let l:last = len(l:out) == a:rows - 1
    if l:last && (!empty(l:queue) || strwidth(l:text) > a:width)
      let l:head = s:head(l:text, a:width - strwidth(s:MORE))
      return add(l:out, substitute(l:head, ' *$', '', '') . s:MORE)
    elseif strwidth(l:text) <= a:width
      call add(l:out, l:text)
    else
      let l:head = s:head(l:text, a:width)
      " Prefer to break at a space, if one is not too far back.
      let l:space = strridx(l:head, ' ')
      if l:text[len(l:head)] !=# ' ' && l:space >= len(l:head) / 2
        let l:head = l:head[: l:space - 1]
      endif
      let l:rest = substitute(l:text[len(l:head) :], '^ *', '', '')
      call add(l:out, l:head)
      if l:rest !=# ''
        call insert(l:queue, l:rest)
      endif
    endif
  endwhile
  return l:out
endfunction

" The longest beginning that fits in {width} cells, marks included.
function! s:head(text, width) abort
  let l:head = ''
  for l:code in str2list(a:text, 1)
    let l:next = l:head . nr2char(l:code, 1)
    if strwidth(l:next) > a:width
      break
    endif
    let l:head = l:next
  endfor
  return l:head
endfunction

let &cpoptions = s:save_cpo
unlet s:save_cpo
