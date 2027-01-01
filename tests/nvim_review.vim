" Press REVIEW_KEYS in the side-by-side view. Reaching the end means it stayed open.
call writefile([expand('%:t')], $SANDBOX . '/seen', 'a')
call feedkeys(eval('"' . $REVIEW_KEYS . '"'), 'tx')
call writefile([expand('%:t')], $SANDBOX . '/open', 'a')
if !empty(v:errmsg) | call writefile([v:errmsg], $SANDBOX . '/errors', 'a') | endif
noautocmd wqa
