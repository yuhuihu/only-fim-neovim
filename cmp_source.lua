-- fim-completion/lua/fim-completion/cmp_source.lua
local source = {}

function source.new()
    return setmetatable({}, { __index = source })
end

function source:get_trigger_characters()
    return { '\n', ' ', '.', '(', '[', '{', ':' }
end

function source:get_keyword_pattern()
    return '.*'
end

function source:complete(params, callback)
    local fim = require('fim-completion.completion')
    fim.complete(params, callback)
end

function source:resolve(completion_item, callback)
    callback(completion_item)
end

function source:execute(completion_item, callback)
    callback(completion_item)
end

return source
