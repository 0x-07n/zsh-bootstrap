" Markdown indentation can carry meaning. Keep it when no indent engine is configured.
if empty(&l:indentexpr) && empty(&equalprg) && !&l:cindent && !&l:lisp
    setlocal indentexpr=-1
    let s:undo = get(b:, 'undo_indent', '')
    let b:undo_indent = (empty(s:undo) ? '' : s:undo . ' | ') . 'setlocal indentexpr<'
    unlet s:undo
endif
