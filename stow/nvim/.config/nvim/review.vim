" Yes/no keys for Git's side-by-side diff, opened by Space g d or Ctrl+t in
" Lazygit. Left is a temporary copy of Git's version, right is the real file.
" Yes copies the new lines left, so the change stops showing. Nothing is staged.
let s:done = []
wincmd l
let s:new = bufnr()
wincmd h
let s:old = bufnr()
wincmd l

" Position in the file's own undo history, to tell typing from answers.
function! s:seq() abort
  return undotree(s:new).seq_cur
endfunction
let s:start = s:seq()

" Next change, or the first one left when there is none below.
function! s:next() abort
  let line = line('.')
  silent! normal! ]c
  if line('.') == line && !diff_hlID(line, 1)
    call s:first()
  endif
endfunction

function! s:first() abort
  normal! gg
  if !diff_hlID('.', 1) && !diff_filler(1)
    silent! normal! ]c
  endif
endfunction

function! s:answer(yes, range) abort
  let target = a:yes ? s:old : s:new
  let tick = getbufvar(target, 'changedtick')
  execute 'silent! ' . a:range . (a:yes ? 'diffput' : 'diffget')
  if getbufvar(target, 'changedtick') != tick
    call add(s:done, [target, s:seq()])
  endif
  diffupdate
  " Nothing left to answer: save and close. Git then opens the next file.
  if getbufline(s:old, 1, '$') ==# getbufline(s:new, 1, '$')
    noautocmd wqa
  elseif a:range ==# ''
    call s:next()
  endif
endfunction

" Undo typing or the last answer, never the AI's or older edits.
function! s:undo() abort
  if s:seq() > (empty(s:done) ? s:start : s:done[-1][1])
    call win_execute(bufwinid(s:new), 'silent undo')
  elseif empty(s:done)
    echo 'Nothing to undo'
  else
    call win_execute(bufwinid(remove(s:done, -1)[0]), 'silent undo')
  endif
  diffupdate
endfunction

nnoremap <buffer><nowait> y <Cmd>call <SID>answer(1, '')<CR>
nnoremap <buffer><nowait> n <Cmd>call <SID>answer(0, '')<CR>
xnoremap <buffer><nowait> y :<C-u>call <SID>answer(1, "'<,'>")<CR>
xnoremap <buffer><nowait> n :<C-u>call <SID>answer(0, "'<,'>")<CR>
nnoremap <buffer><nowait> u <Cmd>call <SID>undo()<CR>
" noautocmd: saving here must not reformat lines nobody reviewed.
nnoremap <buffer><nowait> q <Cmd>noautocmd wqa<CR>
" A failing exit tells Git to stop instead of opening the next file.
nnoremap <buffer><nowait> Q <Cmd>noautocmd wa <Bar> cquit<CR>

call setwinvar(bufwinid(s:old), '&winbar', ' OLD')
setlocal winbar=\ NEW\ \ y\ yes\ \ n\ no\ \ i\ edit\ \ u\ undo\ \ q\ later\ \ Q\ stop
call s:first()
