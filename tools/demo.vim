" The vimrc of the recordings.  usage: vim -Nu tools/demo.vim -i NONE '+Nenga 2027 ja'
set encoding=utf-8 nocompatible noswapfile shortmess+=I
let &runtimepath = expand('<sfile>:p:h:h') . ',' . &runtimepath
if $COLORTERM =~# 'truecolor'
  set termguicolors
endif
set background=dark
highlight EndOfBuffer guifg=#36415f ctermfg=238
