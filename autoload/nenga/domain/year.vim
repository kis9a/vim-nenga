scriptencoding utf-8
" Pure rules about a year: its zodiac animal and its Japanese name.

let s:save_cpo = &cpoptions
set cpoptions&vim

let s:KANJI = split('子丑寅卯辰巳午未申酉戌亥', '\zs')
let s:ANIMALS = ['rat', 'ox', 'tiger', 'rabbit', 'dragon', 'snake',
      \ 'horse', 'sheep', 'monkey', 'rooster', 'dog', 'pig']
let s:DIGITS = split('〇一二三四五六七八九', '\zs')
" [name, first year]
let s:ERAS = [['明治', 1868], ['大正', 1912], ['昭和', 1926], ['平成', 1989], ['令和', 2019]]
" Japan took up the Gregorian calendar on 1 January 1873.
let s:FIRST_GREGORIAN = 1873

" In January this year's card, from February on the next one.
function! nenga#domain#year#coming(now) abort
  let l:year = str2nr(strftime('%Y', a:now), 10)
  return str2nr(strftime('%m', a:now), 10) == 1 ? l:year : l:year + 1
endfunction

" 0 is the rat.  Works for year 0 too, the year before year 1.
function! nenga#domain#year#zodiac(year) abort
  return (a:year + 8) % 12
endfunction

function! nenga#domain#year#kanji(year, names) abort
  let l:kanji = s:KANJI[nenga#domain#year#zodiac(a:year)]
  return get(a:names, l:kanji, l:kanji)
endfunction

function! nenga#domain#year#animal(year, names) abort
  let l:animal = s:ANIMALS[nenga#domain#year#zodiac(a:year)]
  return tolower(get(a:names, l:animal, l:animal))
endfunction

" {'sheep': 'goat', '未': '羊'}: 2 to 8 letters for an English name, one
" full-width character for a Japanese one.
function! nenga#domain#year#are_animals(names) abort
  for [l:from, l:to] in items(a:names)
    if type(l:to) != v:t_string
      return 0
    elseif index(s:ANIMALS, l:from) >= 0
      let l:ok = l:to =~# '^\a\{2,8}$'
    else
      let l:ok = index(s:KANJI, l:from) >= 0 && len(str2list(l:to, 1)) == 1 && strwidth(l:to) == 2
    endif
    if !l:ok
      return 0
    endif
  endfor
  return 1
endfunction

function! nenga#domain#year#is_era(era) abort
  return type(a:era) == v:t_list && len(a:era) == 2
        \ && type(a:era[0]) == v:t_string && a:era[0] =~# '^[一-龠々]\{1,3}$'
        \ && type(a:era[1]) == v:t_number && a:era[1] > 2019
endfunction

" The Japanese name of the year, as used on its New Year's Day.
" The day on which an era began was never a New Year's Day, so the first year
" of an era still has the name of the era before: 2019 opened as 平成三十一年.
" Without a known era: the digits, 二一二〇年.
function! nenga#domain#year#japanese(year, extra_era) abort
  if a:year >= s:FIRST_GREGORIAN
    let l:eras = empty(a:extra_era) ? s:ERAS : s:ERAS + [a:extra_era]
    for [l:name, l:first] in reverse(copy(l:eras))
      if l:first < a:year
        let l:count = a:year - l:first + 1
        if l:count <= 99
          return l:name . s:number(l:count) . '年'
        endif
        break
      endif
    endfor
  endif
  return join(map(split(string(a:year), '\zs'), 's:DIGITS[v:val]'), '') . '年'
endfunction

function! s:number(n) abort
  let l:tens = a:n / 10
  return (l:tens > 1 ? s:DIGITS[l:tens] : '') . (l:tens > 0 ? '十' : '')
        \ . (a:n % 10 > 0 ? s:DIGITS[a:n % 10] : '')
endfunction

let &cpoptions = s:save_cpo
unlet s:save_cpo
