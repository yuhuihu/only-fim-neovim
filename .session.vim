let SessionLoad = 1
let s:so_save = &g:so | let s:siso_save = &g:siso | setg so=0 siso=0 | setl so=-1 siso=-1
let v:this_session=expand("<sfile>:p")
silent only
silent tabonly
cd ~/.config/nvim/lua/fim-completion
if expand('%') == '' && !&modified && line('$') <= 1 && getline(1) == ''
  let s:wipebuf = bufnr('%')
endif
let s:shortmess_save = &shortmess
if &shortmess =~ 'A'
  set shortmess=aoOA
else
  set shortmess=aoO
endif
badd +98 completion.lua
badd +361 term://~/.config/nvim/lua/fim-completion//47772:/bin/zsh
badd +0 term://~/.config/nvim/lua/fim-completion//8816:/bin/zsh
argglobal
%argdel
set lines=88 columns=231
edit completion.lua
let s:save_splitbelow = &splitbelow
let s:save_splitright = &splitright
set splitbelow splitright
wincmd _ | wincmd |
vsplit
1wincmd h
wincmd w
wincmd _ | wincmd |
split
1wincmd k
wincmd w
let &splitbelow = s:save_splitbelow
let &splitright = s:save_splitright
wincmd t
let s:save_winminheight = &winminheight
let s:save_winminwidth = &winminwidth
set winminheight=0
set winheight=1
set winminwidth=0
set winwidth=1
exe 'vert 1resize ' . ((&columns * 110 + 115) / 231)
exe '2resize ' . ((&lines * 20 + 44) / 88)
exe 'vert 2resize ' . ((&columns * 120 + 115) / 231)
exe '3resize ' . ((&lines * 65 + 44) / 88)
exe 'vert 3resize ' . ((&columns * 120 + 115) / 231)
argglobal
balt completion.lua
setlocal foldmethod=marker
setlocal foldexpr=v:lua.vim.treesitter.foldexpr()
setlocal foldmarker={{{,}}}
setlocal foldignore=#
setlocal foldlevel=0
setlocal foldminlines=1
setlocal foldnestmax=20
setlocal foldenable
let s:l = 98 - ((53 * winheight(0) + 43) / 86)
if s:l < 1 | let s:l = 1 | endif
keepjumps exe s:l
normal! zt
keepjumps 98
normal! 0
wincmd w
argglobal
if bufexists(fnamemodify("term://~/.config/nvim/lua/fim-completion//8816:/bin/zsh", ":p")) | buffer term://~/.config/nvim/lua/fim-completion//8816:/bin/zsh | else | edit term://~/.config/nvim/lua/fim-completion//8816:/bin/zsh | endif
if &buftype ==# 'terminal'
  silent file term://~/.config/nvim/lua/fim-completion//8816:/bin/zsh
endif
balt term://~/.config/nvim/lua/fim-completion//47772:/bin/zsh
setlocal foldmethod=marker
setlocal foldexpr=0
setlocal foldmarker={{{,}}}
setlocal foldignore=#
setlocal foldlevel=0
setlocal foldminlines=1
setlocal foldnestmax=20
setlocal foldenable
let s:l = 14 - ((13 * winheight(0) + 10) / 20)
if s:l < 1 | let s:l = 1 | endif
keepjumps exe s:l
normal! zt
keepjumps 14
normal! 0
wincmd w
argglobal
if bufexists(fnamemodify("term://~/.config/nvim/lua/fim-completion//47772:/bin/zsh", ":p")) | buffer term://~/.config/nvim/lua/fim-completion//47772:/bin/zsh | else | edit term://~/.config/nvim/lua/fim-completion//47772:/bin/zsh | endif
if &buftype ==# 'terminal'
  silent file term://~/.config/nvim/lua/fim-completion//47772:/bin/zsh
endif
balt completion.lua
setlocal foldmethod=marker
setlocal foldexpr=0
setlocal foldmarker={{{,}}}
setlocal foldignore=#
setlocal foldlevel=0
setlocal foldminlines=1
setlocal foldnestmax=20
setlocal foldenable
let s:l = 344 - ((34 * winheight(0) + 32) / 65)
if s:l < 1 | let s:l = 1 | endif
keepjumps exe s:l
normal! zt
keepjumps 344
normal! 0
wincmd w
exe 'vert 1resize ' . ((&columns * 110 + 115) / 231)
exe '2resize ' . ((&lines * 20 + 44) / 88)
exe 'vert 2resize ' . ((&columns * 120 + 115) / 231)
exe '3resize ' . ((&lines * 65 + 44) / 88)
exe 'vert 3resize ' . ((&columns * 120 + 115) / 231)
tabnext 1
if exists('s:wipebuf') && len(win_findbuf(s:wipebuf)) == 0 && getbufvar(s:wipebuf, '&buftype') isnot# 'terminal'
  silent exe 'bwipe ' . s:wipebuf
endif
unlet! s:wipebuf
set winheight=1 winwidth=20
let &shortmess = s:shortmess_save
let &winminheight = s:save_winminheight
let &winminwidth = s:save_winminwidth
let s:sx = expand("<sfile>:p:r")."x.vim"
if filereadable(s:sx)
  exe "source " . fnameescape(s:sx)
endif
let &g:so = s:so_save | let &g:siso = s:siso_save
set hlsearch
doautoall SessionLoadPost
unlet SessionLoad
" vim: set ft=vim :
