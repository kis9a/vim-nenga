#!/bin/sh
# Record media/nenga-{en,ja}.{mp4,gif,png}, or with "letter" the file of the
# s key in a Vim without settings, media/nenga-letter.gif.  Needs vhs, ffmpeg.
# usage: tools/record.sh en|ja|letter [year]
set -e
cd "$(dirname "$0")/.."
lang=$1
year=${2:-2027}
out=media/nenga-$lang
work=$(mktemp -d)
tape=$work/$lang.tape
if [ "$lang" = letter ]; then
  vim -Nu tools/demo.vim -i NONE -n -es -c "call writefile(nenga#domain#card#letter(nenga#domain#card#compose($year, 'en', {'message': '', 'era': [], 'animals': {}})), '$work/nenga-$year.txt')" -c 'qall!' </dev/null
  out=$work/letter
fi
cat >"$tape" <<T
Output "$out.mp4"
Set Shell bash
Set FontFamily "Iosevka"
Set FontSize 26
Set LetterSpacing 0
Set LineHeight 1.0
Set Width 1280
Set Height 720
Set Padding 0
Set Framerate 25
Set TypingSpeed 90ms
Set Theme { "background": "#1b2238", "foreground": "#aab3cc", "cursor": "#aab3cc", "black": "#1b2238", "red": "#c8372d", "green": "#8d97b5", "yellow": "#8d97b5", "blue": "#8d97b5", "magenta": "#8d97b5", "cyan": "#8d97b5", "white": "#f4efe4", "brightBlack": "#6f7a99", "brightRed": "#c8372d", "brightGreen": "#8d97b5", "brightYellow": "#8d97b5", "brightBlue": "#8d97b5", "brightMagenta": "#8d97b5", "brightCyan": "#8d97b5", "brightWhite": "#f4efe4" }
Env LC_ALL "en_US.UTF-8"
Env COLORTERM "truecolor"
T
if [ "$lang" = letter ]; then
  cat >>"$tape" <<T
Hide
Type "cd $work; PS1='$ '; alias vim='vim -i NONE'; clear"
Enter
Sleep 500ms
Show
Sleep 400ms
Type "vim --clean nenga-$year.txt"
Sleep 400ms
Enter
Sleep 2500ms
Type ":74vs"
Sleep 800ms
Enter
Sleep 4s
T
else
  cat >>"$tape" <<T
Hide
Type "PS1=; clear; vim -Nu tools/demo.vim -i NONE"
Enter
Sleep 1500ms
Show
Sleep 400ms
Type ":Nenga $year $lang"
Sleep 400ms
Enter
Sleep 10500ms
Screenshot $out.png
Sleep 500ms
T
fi
vhs "$tape"
ffmpeg -v error -y -i "$out.mp4" -vf "fps=12,scale=960:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=128[p];[b][p]paletteuse=dither=none" "media/nenga-$lang.gif"
