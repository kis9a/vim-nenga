scriptencoding utf-8
let s:suite = themis#suite('domain_text')
let s:assert = themis#helper('assert')

function! s:suite.before_each() abort
  call NengaTestReset()
endfunction

function! s:suite.sanitize() abort
  for [l:in, l:out] in [
        \ ['', ''], ['  ', ''], [" a\tb  c ", 'a b c'], ["a\<Esc>[31mb", 'a [31mb'],
        \ ["\u200bあ\u202eい\ufeff", 'あい'], ["\u0301a", 'a'], ["e\u0301", "e\u0301"], [" \u0301", ''],
        \ ["か\u3099", "か\u3099"], ["\U1F468\u200D\U1F469\u200D\U1F467", "\U1F468\U1F469\U1F467"],
        \ ["\U1F44D\U1F3FD", "\U1F44D"], ["\u2764\ufe0f", "\u2764"],
        \ ['a' . repeat("\u0301", 9), 'a' . repeat("\u0301", 4)]]
    call s:assert.equals(nenga#domain#text#sanitize(l:in), l:out, string(l:in))
    call s:assert.equals(nenga#domain#text#sanitize(l:out), l:out, 'again: ' . string(l:in))
  endfor
endfunction

function! s:suite.broken_bytes_do_no_harm() abort
  for l:in in ["\x82\xff", "a\xe3\x81", "\xed\xa0\x80", "\xf8\x88\x80\x80\x80"]
    let l:out = nenga#domain#text#sanitize(l:in)
    call s:assert.equals(list2str(str2list(l:out, 1), 1), l:out)
  endfor
endfunction

function! s:suite.fit() abort
  for [l:text, l:rows] in [
        \ ['', []], [" \n ", []], ['short', ['short']], ["one\ntwo", ['one', 'two']],
        \ ['0123456789', ['0123456789']], ['0123456789a', ['0123456789', 'a']],
        \ ['hello world today', ['hello', 'world t...']], ['hello world', ['hello', 'world']],
        \ ["a\nb\nc", ['a', 'b...']], ['0123456789 abc', ['0123456789', 'abc']],
        \ ['あいうえおか', ['あいうえお', 'か']], ['aあいうえお', ['aあいうえ', 'お']],
        \ ['あいうえおかきくけこさ', ['あいうえお', 'かきく...']]]
    call s:assert.equals(nenga#domain#text#fit(l:text, 10, 2), l:rows, l:text)
  endfor
endfunction

function! s:suite.never_too_wide() abort
  let l:pieces = ['a', ' ', 'あ', "e\u0301", "か\u3099", "\U1F411", "\U1F1EF\U1F1F5", '…', "\t", "\U1F468\u200D\U1F469", 'ｱ', "\u0e01\u0e34"]
  let l:seed = 7
  for l:ambiwidth in ['single', 'double']
    let &ambiwidth = l:ambiwidth
    for l:i in range(300)
      let l:text = ''
      for l:j in range(l:i % 60)
        let l:seed = (l:seed * 1103 + 12345) % 65536
        let l:text .= l:pieces[l:seed / 7 % len(l:pieces)]
      endfor
      let l:rows = nenga#domain#text#fit(l:text, 11, 2)
      call s:assert.true(len(l:rows) <= 2)
      call s:assert.true(empty(filter(copy(l:rows), 'strwidth(v:val) > 11 || strwidth(v:val) == 0')), string([l:text, l:rows]))
    endfor
  endfor
endfunction

function! s:suite.a_very_long_message() abort
  let l:start = reltime()
  let l:rows = nenga#domain#text#fit(repeat('長い文 ', 100000), 62, 2)
  call s:assert.equals(len(l:rows), 2)
  call s:assert.true(reltimefloat(reltime(l:start)) < 2.0)
endfunction
