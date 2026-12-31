scriptencoding utf-8
" Pure drawing: a year and a language become rows of equal display width,
" joined into one line.  Wrapped at that width, the line is the card.

let s:save_cpo = &cpoptions
set cpoptions&vim

" 5x9, one full-width character for each '#'.
let s:THIN = {
      \ '0': [' ### ', '#   #', '#   #', '#   #', '#   #', '#   #', '#   #', '#   #', ' ### '],
      \ '1': ['  #  ', ' ##  ', '# #  ', '  #  ', '  #  ', '  #  ', '  #  ', '  #  ', '#####'],
      \ '2': [' ### ', '#   #', '    #', '    #', '   # ', '  #  ', ' #   ', '#    ', '#####'],
      \ '3': [' ### ', '#   #', '    #', '    #', '  ## ', '    #', '    #', '#   #', ' ### '],
      \ '4': ['   # ', '  ## ', '  ## ', ' # # ', ' # # ', '#  # ', '#####', '   # ', '   # '],
      \ '5': ['#####', '#    ', '#    ', '#### ', '    #', '    #', '    #', '#   #', ' ### '],
      \ '6': [' ### ', '#   #', '#    ', '#    ', '#### ', '#   #', '#   #', '#   #', ' ### '],
      \ '7': ['#####', '    #', '    #', '   # ', '   # ', '  #  ', '  #  ', ' #   ', ' #   '],
      \ '8': [' ### ', '#   #', '#   #', '#   #', ' ### ', '#   #', '#   #', '#   #', ' ### '],
      \ '9': [' ### ', '#   #', '#   #', '#   #', ' ####', '    #', '    #', '#   #', ' ### '],
      \ }

" Strokes in reading order: [first row, last row, place].  A stroke is the
" full width of the digit ('='), or a stem on the left, right or middle.
let s:BOLD = {
      \ '0': [[0, 1, '='], [2, 5, '<'], [2, 5, '>'], [6, 7, '=']],
      \ '1': [[0, 7, '|']],
      \ '2': [[0, 1, '='], [2, 2, '>'], [3, 4, '='], [5, 5, '<'], [6, 7, '=']],
      \ '3': [[0, 1, '='], [2, 2, '>'], [3, 4, '='], [5, 5, '>'], [6, 7, '=']],
      \ '4': [[0, 2, '<'], [0, 2, '>'], [3, 4, '='], [5, 7, '>']],
      \ '5': [[0, 1, '='], [2, 2, '<'], [3, 4, '='], [5, 5, '>'], [6, 7, '=']],
      \ '6': [[0, 1, '='], [2, 2, '<'], [3, 4, '='], [5, 5, '<'], [5, 5, '>'], [6, 7, '=']],
      \ '7': [[0, 1, '='], [2, 7, '>']],
      \ '8': [[0, 1, '='], [2, 2, '<'], [2, 2, '>'], [3, 4, '='], [5, 5, '<'], [5, 5, '>'], [6, 7, '=']],
      \ '9': [[0, 1, '='], [2, 2, '<'], [2, 2, '>'], [3, 4, '='], [5, 5, '>'], [6, 7, '=']],
      \ }

let s:MESSAGE_ROWS = 2

" First line of the file for someone else: how to open it, and where it is
" from.  Two columns more than the card is the least a split needs.
let s:HOW_TO = {
      \ 'ja': 'vim --clean で開いて :%dvs （端末は%d桁から。vim-nenga）',
      \ 'en': 'Open with vim --clean, then type :%dvs (terminal %d+ wide, vim-nenga)',
      \ }

" {opts}: 'message', 'era' and 'animals', already checked.
" Returns {'year', 'lang', 'opts', 'line', 'rows', 'width', 'marks'}.  'marks' is a list of
" [group, byte column, byte length] in the line.
function! nenga#domain#card#compose(year, lang, opts) abort
  let l:card = a:lang ==# 'ja' ? s:japanese(a:year, a:opts) : s:english(a:year, a:opts)
  let l:message = nenga#domain#text#fit(a:opts.message, l:card.width - 8, s:MESSAGE_ROWS)
  if !empty(l:message)
    let l:card.rows += 1
    for l:text in l:message
      let l:column = s:center(l:text, l:card.width)
      " Full-width characters stay on even columns, so that no window of an
      " even width has to break one.
      call add(l:card.items, [l:card.rows, l:column - l:column % 2, l:text, 'NengaMessage'])
      let l:card.rows += 1
    endfor
  endif
  let [l:line, l:marks] = s:join(l:card)
  return {'year': a:year, 'lang': a:lang, 'opts': deepcopy(a:opts),
        \ 'line': l:line, 'rows': l:card.rows, 'width': l:card.width, 'marks': l:marks}
endfunction

" The card as a text file for someone without this plugin.
function! nenga#domain#card#letter(card) abort
  return [printf(s:HOW_TO[a:card.lang], a:card.width, a:card.width + 2), a:card.line]
endfunction

" An item is [row, column, text, group], '' being plain ink.
function! s:japanese(year, opts) abort
  let l:items = []
  let l:digits = split(string(a:year), '\zs')
  let l:left = 17 - 3 * len(l:digits) + 1
  for l:row in range(9)
    for l:i in range(len(l:digits))
      for l:x in range(5)
        if s:THIN[l:digits[l:i]][l:row][l:x] ==# '#'
          call add(l:items, [l:row, 2 * (l:left + 6 * l:i + l:x), nenga#domain#year#kanji(a:year, a:opts.animals), ''])
        endif
      endfor
    endfor
  endfor
  " One of last year's animals is still here, on its way out.
  let l:items[-1][2] = nenga#domain#year#kanji(a:year - 1, a:opts.animals)
  let l:name = split(nenga#domain#year#japanese(a:year, a:opts.era) . '元旦', '\zs')
  for l:i in range(len(l:name))
    call add(l:items, [9 - len(l:name) + l:i, 4, l:name[l:i], 'NengaSmall'])
  endfor
  for l:i in range(4)
    call add(l:items, [2 * l:i, 64, ['謹', '賀', '新', '年'][l:i], 'NengaAccent'])
  endfor
  return {'items': l:items, 'rows': 9, 'width': 70}
endfunction

function! s:english(year, opts) abort
  let l:width = 74
  let l:animal = nenga#domain#year#animal(a:year, a:opts.animals)
  let l:items = []
  let l:title = 'H A P P Y   N E W   Y E A R'
  call add(l:items, [0, s:center(l:title, l:width), l:title, 'NengaAccent'])

  let [l:full, l:stem] = s:strokes(len(l:animal))
  let l:digits = split(string(a:year), '\zs')
  let l:sizes = map(copy(l:digits), 'v:val ==# "1" ? l:stem : l:full')
  let l:total = 3 * (len(l:digits) - 1)
  for l:size in l:sizes
    let l:total += l:size
  endfor
  let l:left = (l:width - l:total) / 2
  for l:i in range(len(l:digits))
    let l:strokes = s:BOLD[l:digits[l:i]]
    for l:stroke in l:strokes
      let [l:first, l:last, l:place] = l:stroke
      let l:size = l:place ==# '=' ? l:full : l:stem
      let l:text = repeat(l:animal, l:size * (l:last - l:first + 1) / len(l:animal) + 1)
      let l:text = l:text[: l:size * (l:last - l:first + 1) - 1]
      " One of last year's animals is still here, on its way out.
      let l:old = l:i == len(l:digits) - 1 && l:stroke is l:strokes[-1]
            \ ? nenga#domain#year#animal(a:year - 1, a:opts.animals) : ''
      let l:text = l:text[: -min([len(l:old), l:size]) - 1] . l:old[: l:size - 1]
      let l:column = l:left + (l:place ==# '>' ? l:full - l:stem : 0)
      for l:row in range(l:first, l:last)
        let l:part = l:text[(l:row - l:first) * l:size : (l:row - l:first + 1) * l:size - 1]
        if l:row == l:last && len(l:old) > l:size
          " Too long for the stem: it sticks out into the empty side.
          let l:part = l:old
          let l:column -= l:place ==# '>' ? len(l:old) - l:size : 0
        endif
        call add(l:items, [2 + l:row, l:column, l:part, ''])
      endfor
    endfor
    let l:left += l:sizes[l:i] + 3
  endfor

  let l:name = 'Year of the ' . toupper(l:animal[0]) . l:animal[1:]
  call add(l:items, [11, s:center(l:name, l:width), l:name, 'NengaSmall'])
  return {'items': l:items, 'rows': 12, 'width': l:width}
endfunction

" [width of a digit, width of a stem] for an animal of {n} letters.  A stroke
" is filled like a small wrapped text of its own; with these sizes the words
" come out whole wherever they can.
function! s:strokes(n) abort
  return get({2: [14, 4], 3: [15, 6], 4: [14, 4], 6: [15, 6], 7: [14, 5]}, a:n, [15, 5])
endfunction

function! s:center(text, width) abort
  return (a:width - strwidth(a:text)) / 2
endfunction

function! s:join(card) abort
  let l:line = ''
  let l:marks = []
  let l:row = 0
  let l:used = 0
  for [l:at, l:column, l:text, l:group] in sort(copy(a:card.items), 's:compare')
    let l:line .= repeat(' ', (l:at - l:row) * a:card.width + l:column - l:used)
    if l:group !=# ''
      call add(l:marks, [l:group, len(l:line) + 1, len(l:text)])
    endif
    let l:line .= l:text
    let l:row = l:at
    let l:used = l:column + strwidth(l:text)
  endfor
  return [l:line . repeat(' ', (a:card.rows - l:row) * a:card.width - l:used), l:marks]
endfunction

function! s:compare(a, b) abort
  return a:a[0] == a:b[0] ? a:a[1] - a:b[1] : a:a[0] - a:b[0]
endfunction

let &cpoptions = s:save_cpo
unlet s:save_cpo
