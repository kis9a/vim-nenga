scriptencoding utf-8
let s:suite = themis#suite('domain_year')
let s:assert = themis#helper('assert')

function! s:suite.known_years() abort
  for [l:year, l:kanji, l:name] in [
        \ [2020, '子', 'rat'], [2021, '丑', 'ox'], [2022, '寅', 'tiger'], [2023, '卯', 'rabbit'],
        \ [2024, '辰', 'dragon'], [2025, '巳', 'snake'], [2026, '午', 'horse'], [2027, '未', 'sheep'],
        \ [2028, '申', 'monkey'], [2029, '酉', 'rooster'], [2030, '戌', 'dog'], [2031, '亥', 'pig'],
        \ [2000, '辰', 'dragon'], [1984, '子', 'rat'], [1868, '辰', 'dragon'], [645, '巳', 'snake'], [4, '子', 'rat']]
    call s:assert.equals(nenga#domain#year#kanji(l:year, {}), l:kanji, l:year)
    call s:assert.equals(nenga#domain#year#animal(l:year, {}), l:name, l:year)
  endfor
endfunction

function! s:suite.all_years_follow_each_other() abort
  let l:order = split('子丑寅卯辰巳午未申酉戌亥', '\zs')
  let l:place = index(l:order, '子')      " year 4
  for l:year in range(4, 9999)
    call s:assert.equals(nenga#domain#year#kanji(l:year, {}), l:order[l:place], l:year)
    let l:place = l:place == 11 ? 0 : l:place + 1
  endfor
  call s:assert.equals(map(range(0, 3), 'nenga#domain#year#kanji(v:val, {})'), ['申', '酉', '戌', '亥'])
endfunction

" The name on New Year's Day, not the one the year ended with.
function! s:suite.japanese_years() abort
  for [l:year, l:name] in [
        \ [2027, '令和九年'], [2028, '令和十年'], [2034, '令和十六年'], [2038, '令和二十年'], [2020, '令和二年'],
        \ [2019, '平成三十一年'], [1990, '平成二年'], [1989, '昭和六十四年'], [1927, '昭和二年'],
        \ [1926, '大正十五年'], [1913, '大正二年'], [1912, '明治四十五年'], [1873, '明治六年'],
        \ [1872, '一八七二年'], [794, '七九四年'], [1, '一年'],
        \ [2117, '令和九十九年'], [2118, '二一一八年'], [9999, '九九九九年']]
    call s:assert.equals(nenga#domain#year#japanese(l:year, []), l:name)
  endfor
endfunction

function! s:suite.an_era_of_the_future() abort
  let l:era = ['新元', 2040]
  call s:assert.true(nenga#domain#year#is_era(l:era))
  call s:assert.equals(nenga#domain#year#japanese(2040, l:era), '令和二十二年')
  call s:assert.equals(nenga#domain#year#japanese(2041, l:era), '新元二年')
  call s:assert.equals(nenga#domain#year#japanese(2027, l:era), '令和九年')
  for l:bad in ['x', ['x', 2040], ['新元', '2040'], ['新元', 2000], ['新元'], ['新元号名前', 2040], [1, 2]]
    call s:assert.false(nenga#domain#year#is_era(l:bad), string(l:bad))
  endfor
endfunction

function! s:suite.the_coming_year() abort
  for [l:date, l:year] in [['2026-12-31', 2027], ['2027-01-01', 2027], ['2027-01-31', 2027],
        \ ['2027-02-01', 2028], ['2027-07-01', 2028], ['2027-12-01', 2028]]
    let l:days = s:days(split(l:date, '-'))
    " Noon in UTC may be the next day in the far east; go back to local noon.
    let l:now = l:days * 86400 + 43200
    let l:now -= (str2nr(strftime('%H', l:now), 10) - 12) * 3600
    call s:assert.equals(strftime('%Y-%m-%d', l:now), l:date)
    call s:assert.equals(nenga#domain#year#coming(l:now), l:year, l:date)
  endfor
endfunction

function! s:days(date) abort
  let [l:y, l:m, l:d] = map(copy(a:date), 'str2nr(v:val, 10)')
  let l:y -= l:m <= 2
  let l:m += l:m <= 2 ? 9 : -3
  return 365 * l:y + l:y / 4 - l:y / 100 + l:y / 400 + (153 * l:m + 2) / 5 + l:d - 719469
endfunction

function! s:suite.other_names() abort
  let l:names = {'sheep': 'Goat', '未': '羊'}
  call s:assert.true(nenga#domain#year#are_animals(l:names))
  call s:assert.equals(nenga#domain#year#animal(2027, l:names), 'goat')
  call s:assert.equals(nenga#domain#year#kanji(2027, l:names), '羊')
  call s:assert.equals(nenga#domain#year#animal(2028, l:names), 'monkey')
  for l:bad in [{'cat': 'cat'}, {'sheep': 'x'}, {'sheep': 'a b'}, {'sheep': 1}, {'sheep': 'extremelylong'}, {'未': 'a'}, {'未': '羊羊'}]
    call s:assert.false(nenga#domain#year#are_animals(l:bad), string(l:bad))
  endfor
endfunction
