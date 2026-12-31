scriptencoding utf-8
let s:suite = themis#suite('storage_file')
let s:assert = themis#helper('assert')

function! s:suite.before_each() abort
  let s:dir = tempname()
  call mkdir(s:dir)
endfunction

function! s:suite.after_each() abort
  call setfperm(s:dir, 'rwx------')
  call delete(s:dir, 'rf')
endfunction

function! s:create(...) abort
  return nenga#storage#file#create(s:dir, 'nenga-2027', a:0 ? a:1 : ['a', '未'])
endfunction

function! s:suite.a_new_file() abort
  call s:assert.equals(s:create(), {'ok': 1, 'path': s:dir . '/nenga-2027.txt', 'error': '', 'new': 1})
  call s:assert.equals(readfile(s:dir . '/nenga-2027.txt', 'b'), ['a', '未', ''])
endfunction

function! s:suite.never_over_something() abort
  call writefile(['mine'], s:dir . '/nenga-2027.txt')
  call mkdir(s:dir . '/nenga-2027-2.txt')
  if has('unix')
    call system('ln -s /nowhere/at/all ' . shellescape(s:dir . '/nenga-2027-3.txt'))
  else
    call writefile([], s:dir . '/nenga-2027-3.txt')
  endif
  call s:assert.equals(s:create().path, s:dir . '/nenga-2027-4.txt')
  call s:assert.equals(readfile(s:dir . '/nenga-2027.txt'), ['mine'])
endfunction

function! s:suite.the_same_card_twice_is_one_file() abort
  call s:create()
  call s:assert.equals(s:create(), {'ok': 1, 'path': s:dir . '/nenga-2027.txt', 'error': '', 'new': 0})
  call s:assert.equals(s:create(['a', '午']).path, s:dir . '/nenga-2027-2.txt')
  call s:assert.equals(s:create(['a', '午']).path, s:dir . '/nenga-2027-2.txt')
  call s:assert.equals(len(glob(s:dir . '/*', 1, 1)), 2)
endfunction

function! s:suite.gives_up_after_many() abort
  for l:i in range(1, 99)
    call s:assert.true(s:create([string(l:i)]).ok)
  endfor
  call s:assert.equals(s:create().error, 'exists')
  call s:assert.equals(len(glob(s:dir . '/*', 1, 1)), 99)
endfunction

function! s:suite.no_place_to_write() abort
  call setfperm(s:dir, 'r-xr-xr-x')
  call s:assert.equals([s:create().ok, s:create().error], [0, 'write'])
  call s:assert.equals(glob(s:dir . '/*', 1, 1), [])
  let l:r = nenga#storage#file#create(s:dir . '/none', 'nenga-2027', ['a'])
  call s:assert.equals([l:r.ok, l:r.error], [0, 'write'])
endfunction
