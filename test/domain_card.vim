scriptencoding utf-8
let s:suite = themis#suite('domain_card')
let s:assert = themis#helper('assert')

function! s:suite.before_each() abort
  call NengaTestReset()
endfunction

function! s:compose(year, lang, ...) abort
  return nenga#domain#card#compose(a:year, a:lang, extend({'message': '', 'era': [], 'animals': {}}, a:0 ? a:1 : {}))
endfunction

" Cut the line where a window of the card's width breaks it.  Fails if a
" character stands across the edge.
function! s:rows(card) abort
  let l:rows = ['']
  for l:code in str2list(a:card.line, 1)
    let l:char = nr2char(l:code, 1)
    if strwidth(l:rows[-1] . l:char) > a:card.width
      call add(l:rows, '')
    endif
    let l:rows[-1] .= l:char
  endfor
  for l:row in l:rows
    if strwidth(l:row) != a:card.width
      throw 'not as wide as the card: ' . l:row
    endif
  endfor
  return l:rows
endfunction

" The picture of the first card, orikaeshi.vim, still comes out the same.
function! s:suite.the_card_it_began_with() abort
  let l:picture = [
        \ '．．．．．．．羊羊羊．．．羊羊羊．．．羊羊羊．．羊羊羊羊羊．．．謹．．',
        \ '．．．．．．羊．．．羊．羊．．．羊．羊．．．羊．．．．．羊．．．．．．',
        \ '．．．．．．．．．．羊．羊．．．羊．．．．．羊．．．．．羊．．．賀．．',
        \ '．．令．．．．．．．羊．羊．．．羊．．．．．羊．．．．羊．．．．．．．',
        \ '．．和．．．．．．羊．．羊．．．羊．．．．羊．．．．．羊．．．．新．．',
        \ '．．九．．．．．羊．．．羊．．．羊．．．羊．．．．．羊．．．．．．．．',
        \ '．．年．．．．羊．．．．羊．．．羊．．羊．．．．．．羊．．．．．年．．',
        \ '．．元．．．羊．．．．．羊．．．羊．羊．．．．．．羊．．．．．．．．．',
        \ '．．旦．．．羊羊羊羊羊．．羊羊羊．．羊羊羊羊羊．．午．．．．．．．．．']
  let l:card = s:compose(2027, 'ja', {'animals': {'未': '羊'}})
  call s:assert.equals(s:rows(l:card), map(l:picture, 'substitute(v:val, "．", "  ", "g")'))
endfunction

function! s:suite.english_2027() abort
  call s:assert.equals(map(s:rows(s:compose(2027, 'en')), 'substitute(v:val, " *$", "", "")'), [
        \ '                       H A P P Y   N E W   Y E A R',
        \ '',
        \ '  sheepsheepsheep   sheepsheepsheep   sheepsheepsheep   sheepsheepsheep',
        \ '  sheepsheepsheep   sheepsheepsheep   sheepsheepsheep   sheepsheepsheep',
        \ '            sheep   sheep     sheep             sheep             sheep',
        \ '  sheepsheepsheep   sheep     sheep   sheepsheepsheep             sheep',
        \ '  sheepsheepsheep   sheep     sheep   sheepsheepsheep             sheep',
        \ '  sheep             sheep     sheep   sheep                       sheep',
        \ '  sheepsheepsheep   sheepsheepsheep   sheepsheepsheep             sheep',
        \ '  sheepsheepsheep   sheepsheepsheep   sheepsheepsheep             horse',
        \ '',
        \ '                            Year of the Sheep'])
  call s:assert.equals(s:compose(2027, 'en').line, substitute(s:compose(2027, 'en').line, '[^ -~]', '', 'g'))
endfunction

function! s:suite.rows_are_even_in_any_year() abort
  for l:ambiwidth in ['single', 'double']
    let &ambiwidth = l:ambiwidth
    for l:year in range(1, 30) + range(1860, 2060) + range(100, 9999, 173) + [9999]
      for l:lang in ['ja', 'en']
        let l:card = s:compose(l:year, l:lang)
        call s:assert.equals(len(s:rows(l:card)), l:card.rows, l:year . l:lang)
      endfor
    endfor
  endfor
endfunction

" One, and only one, of last year's animals.
function! s:suite.one_of_last_year() abort
  for l:year in range(1, 12) + range(2020, 2045) + [9999]
    let l:line = s:compose(l:year, 'ja').line
    call s:assert.equals(count(l:line, nenga#domain#year#kanji(l:year - 1, {})), 1, l:year)
    call s:assert.true(count(l:line, nenga#domain#year#kanji(l:year, {})) >= 8, l:year)
    let l:line = s:compose(l:year, 'en').line
    call s:assert.equals(count(l:line, nenga#domain#year#animal(l:year - 1, {})), 1, l:year)
  endfor
endfunction

function! s:suite.any_message_keeps_the_rows_even() abort
  let l:before = s:rows(s:compose(2027, 'ja'))
  for l:message in ['a', 'よろしく', "e\u0301 か\u3099", "\U1F411\U1F468\u200D\U1F469", '“…” — ○', "x\ty\nz", repeat('とても長い文 and more ', 50), "\U1F1EF\U1F1F5"]
    for l:ambiwidth in ['single', 'double']
      let &ambiwidth = l:ambiwidth
      for l:lang in ['ja', 'en']
        let l:card = s:compose(2027, l:lang, {'message': l:message})
        let l:rows = s:rows(l:card)
        call s:assert.equals(len(l:rows), l:card.rows, l:message)
        if l:lang ==# 'ja'
          call s:assert.equals(l:rows[: 8], l:before)
        endif
      endfor
    endfor
  endfor
  for l:message in ['', ' ', "\n\n", "\u200b"]
    call s:assert.equals(s:compose(2027, 'ja', {'message': l:message}).rows, 9)
  endfor
endfunction

function! s:suite.marks_point_at_their_text() abort
  let l:card = s:compose(2027, 'ja', {'message': 'hello'})
  let l:text = {}
  for [l:group, l:column, l:length] in l:card.marks
    let l:text[l:group] = get(l:text, l:group, '') . strpart(l:card.line, l:column - 1, l:length)
  endfor
  call s:assert.equals(l:text, {'NengaAccent': '謹賀新年', 'NengaSmall': '令和九年元旦', 'NengaMessage': 'hello'})
endfunction

function! s:suite.other_animals_of_all_lengths() abort
  for l:name in ['ox', 'cat', 'goat', 'mouse', 'rabbit', 'chicken', 'capybara']
    let l:card = s:compose(2027, 'en', {'animals': {'sheep': l:name}})
    call s:assert.equals(len(s:rows(l:card)), l:card.rows, l:name)
    call s:assert.true(l:card.line =~# 'Year of the ' . toupper(l:name[0]) . l:name[1:], l:name)
    for l:year in [2021, 2024, 2027, 2028, 1, 1111]      " as last year's animal
      let l:from = nenga#domain#year#animal(l:year - 1, {})
      if nenga#domain#year#animal(l:year, {}) ==# l:name
        continue
      endif
      let l:card = s:compose(l:year, 'en', {'animals': {l:from: l:name}})
      call s:assert.equals(len(s:rows(l:card)), 12, l:name)
      call s:assert.equals(count(l:card.line, l:name), 1, l:year . l:name)
    endfor
  endfor
endfunction

function! s:suite.letter() abort
  let l:card = s:compose(2027, 'ja', {'message': 'hello'})
  call s:assert.equals(nenga#domain#card#letter(l:card), ['vim --clean で開いて :70vs （端末は72桁から。vim-nenga）', l:card.line])
  let l:card = s:compose(2027, 'en')
  call s:assert.equals(nenga#domain#card#letter(l:card), ['Open with vim --clean, then type :74vs (terminal 76+ wide, vim-nenga)', l:card.line])
endfunction
