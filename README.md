# vim-nenga

A New Year's card for Vim and Neovim. It is one line of text, with no line breaks.

![The window gets narrower until the wrapped line shows 2027, made of the word sheep](media/nenga-en.gif)

`:Nenga` puts the line in a window and changes the width of the window. Nothing else changes: the text stays as it is. At one width, the wrapping lines up and the picture appears.

The number is made of the animal of the year. One animal is left over from last year.

[日本語の説明](README.ja.md)

## Installation

Vim 9.0 or later, or Neovim 0.9 or later. No other dependencies.

With [vim-plug](https://github.com/junegunn/vim-plug):

```vim
Plug 'kis9a/vim-nenga'
```

As a Vim package:

```sh
git clone https://github.com/kis9a/vim-nenga ~/.vim/pack/kis9a/start/vim-nenga
```

For Neovim, clone into `~/.local/share/nvim/site/pack/kis9a/start/vim-nenga`.

With a package, run `:helptags ALL` once to get `:help nenga`.

## Usage

```vim
:Nenga
:Nenga 2028
:Nenga 2028 ja
```

Without a year you get this year's card in January, and next year's card from February on. Any year from 1 to 9999 works. The language is `en` or `ja`; the default follows your locale.

The card opens in its own tab page.

| Key | |
|---|---|
| `<` `>` | narrower, wider |
| `Space` | again from the start |
| `s` | save the card to a file for someone else |
| `q` | close |

When it closes, your windows, options and colors are as they were.

The terminal needs at least 78x17 for the English card and 74x14 for the Japanese one. A message takes two or three more rows.

![The Japanese card for 2027](media/nenga-ja.gif)

## Sending it

Press `s`. The card goes to `nenga-2027.txt` in the current folder, with your message. If there is another file with that name, the card goes to `nenga-2027-2.txt` instead. The same card is saved only once.

The file has two lines: how to open it, and the card. Whoever gets it needs Vim or Neovim, but not this plugin.

```sh
vim --clean nenga-2027.txt
```

Then `:74vs`, or `:70vs` for the Japanese card. The first line of the file says which.

![The file in a Vim without settings: after :74vs the picture appears](media/nenga-letter.gif)

`--clean` leaves out the reader's own settings, since line numbers and the like would shift the picture. The terminal has to be 76 columns wide, or 72 for the Japanese card. Send it as a file: chats often squeeze the spaces.

## Options

| Option | Default | |
|---|---|---|
| `g:nenga_message` | `''` | a name or a few words below the picture, up to two rows |
| `g:nenga_dir` | `''` | folder for the `s` key; empty is the current one |
| `g:nenga_lang` | from `v:lang` | `'en'` or `'ja'` |
| `g:nenga_animals` | `{}` | other names for the animals |
| `g:nenga_era` | `[]` | the Japanese era after Reiwa, once there is one |

```vim
let g:nenga_message = "To Alice\nSee you in spring"
let g:nenga_animals = {'sheep': 'goat'}
```

### Sheep or goat?

羊 can be either, and English uses both names for 2027. This plugin says sheep, since 羊 is a sheep in Japanese. The second line above changes it.

The animal changes on 1 January, as it does in Japan. With the lunar calendar it changes later, in January or February.

See `:help nenga` for the rest: highlight groups, functions and limitations.

## Development

```sh
make deps
make test
make screen
make lint
```

`make test` runs the unit tests in Vim and Neovim. `make screen` runs both editors in a terminal of a given size and compares what is on the screen. It needs a Vim with `+terminal`.

## Reporting a problem

Open an [issue](https://github.com/kis9a/vim-nenga/issues).

## License

[MIT](LICENSE)
