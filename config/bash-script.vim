function! s:NewBashScript() abort
    let l:path = expand('%:p')
    if &buftype !=# '' || getftype(l:path) !=# '' || line('$') != 1 || getline(1) !=# ''
        return
    endif
    call setline(1, ['#!/bin/bash', '', ''])
    call cursor(3, 1)
    let b:zsh_bootstrap_new_script = l:path
endfunction

function! s:PrepareFirstWrite(path) abort
    unlet! b:zsh_bootstrap_first_write
    if a:path ==# get(b:, 'zsh_bootstrap_new_script', '') && getftype(a:path) ==# ''
        let b:zsh_bootstrap_first_write = a:path
    endif
endfunction

function! s:FinishFirstWrite(path) abort
    if a:path !=# get(b:, 'zsh_bootstrap_first_write', '')
        return
    endif
    unlet! b:zsh_bootstrap_first_write b:zsh_bootstrap_new_script
    if getftype(a:path) ==# 'file'
        call system('chmod u+x -- ' . shellescape(a:path))
        if v:shell_error
            echohl WarningMsg
            echomsg 'zsh-bootstrap : impossible de rendre le nouveau script exécutable'
            echohl None
        endif
    endif
endfunction

augroup zsh_bootstrap_bash_script
    autocmd!
    autocmd BufNewFile *.sh call s:NewBashScript()
    autocmd BufWritePre *.sh call s:PrepareFirstWrite(expand('<afile>:p'))
    autocmd BufWritePost *.sh call s:FinishFirstWrite(expand('<afile>:p'))
augroup END
