" nenga.vim - a New Year's card in one long line of text
" License: MIT

if exists('g:loaded_nenga')
  finish
endif
let g:loaded_nenga = 1

let s:save_cpo = &cpoptions
set cpoptions&vim

command! -bar -nargs=* -complete=customlist,nenga#complete Nenga call nenga#open(<f-args>)

let &cpoptions = s:save_cpo
unlet s:save_cpo
