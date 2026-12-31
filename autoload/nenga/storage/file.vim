scriptencoding utf-8
" Writing the card to a new file.  A file that is there stays as it is.

let s:save_cpo = &cpoptions
set cpoptions&vim

let s:MOST = 99

" {folder}/{name}.txt, or {name}-2.txt and so on if that is taken.
" If one of them has these lines already, that is the one: 'new' is 0 then.
" Returns {'ok', 'path', 'error', 'new'}.
function! nenga#storage#file#create(folder, name, lines) abort
  let l:start = substitute(a:folder, '/*$', '', '') . '/' . a:name
  for l:i in range(1, s:MOST)
    let l:path = l:start . (l:i == 1 ? '' : '-' . l:i) . '.txt'
    " Unlike filereadable(), this sees folders and broken links too.
    if getftype(l:path) ==# ''
      return s:write(l:path, a:lines)
    elseif s:has(l:path, a:lines)
      return {'ok': 1, 'path': l:path, 'error': '', 'new': 0}
    endif
  endfor
  return {'ok': 0, 'path': l:start . '.txt', 'error': 'exists', 'new': 0}
endfunction

" Only ordinary files of the right size are read: not a pipe, not a huge one.
function! s:has(path, lines) abort
  if getftype(a:path) !=# 'file' || getfsize(a:path) != len(join(a:lines, "\n")) + 1
    return 0
  endif
  try
    return readfile(a:path) ==# a:lines
  catch
    return 0
  endtry
endfunction

function! s:write(path, lines) abort
  try
    " Vim does not notice a full disk if the last bytes fail, so look again.
    let l:ok = writefile(a:lines, a:path) == 0 && s:has(a:path, a:lines)
  catch
    let l:ok = 0
  endtry
  if !l:ok
    " Half a file is no use to anyone, and it was not there before.
    silent! call delete(a:path)
  endif
  return {'ok': l:ok, 'path': a:path, 'error': l:ok ? '' : 'write', 'new': l:ok}
endfunction

let &cpoptions = s:save_cpo
unlet s:save_cpo
