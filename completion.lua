-- fim-completion/lua/fim-completion/completion.lua

local M = {}

local api = vim.api
local fn = vim.fn

-- 日志工具函数 (Logging utilities - FIXED for async context)
local function log(msg, level)
    level = level or vim.log.levels.INFO
    -- ✅ 使用 vim.schedule 将通知推迟到主事件循环
    vim.schedule(function()
        vim.notify("[FIM] " .. msg, level, {
            title = "FIM Completion"
        })
    end)
end

local function debug(...)
    if vim.g.fim_debug then
        log(string.format(...), vim.log.levels.DEBUG)
    end
end

-- 默认配置 (Default config)
local config = {
    endpoint = "http://localhost:1234/v1/chat/completions",
    model = "qwen2.5-coder-3b-instruct-mlx",
    max_tokens = 100,
    temperature = 0.2,
    context_window = 4096,
    memory_size = 8,
    enabled = true,
    max_context_lines = 50,      -- 最多50行（前后各25行）
    max_context_chars = 2000,    -- 最多2000字符
    memory_size = 3,             -- 减少记忆数量
}

local completion_memory = {}

-- 设置配置 (Setup function)
function M.setup(opts)
    config = vim.tbl_deep_extend("force", config, opts or {})
    log(string.format("配置已更新: endpoint=%s, model=%s", config.endpoint, config.model))
end

-- 添加到记忆队列 (Add to memory)
local function add_to_memory(text)
    table.insert(completion_memory, 1, text)
    if #completion_memory > config.memory_size then
        table.remove(completion_memory)
    end
end

-- fim-completion/lua/fim-completion/completion.lua


-- 智能截断上下文
local function truncate_context(prefix, suffix)
    local lines_before = vim.split(prefix, "\n")
    local lines_after = vim.split(suffix, "\n")
    
    -- ✅ 限制行数：只取光标前后各 N/2 行
    local max_lines_before = math.floor(config.max_context_lines / 2)
    local max_lines_after = config.max_context_lines - max_lines_before
    
    if #lines_before > max_lines_before then
        lines_before = vim.list_slice(lines_before, #lines_before - max_lines_before + 1, #lines_before)
        prefix = table.concat(lines_before, "\n")
    end
    
    if #lines_after > max_lines_after then
        lines_after = vim.list_slice(lines_after, 1, max_lines_after)
        suffix = table.concat(lines_after, "\n")
    end
    
    -- ✅ 限制字符数：如果还超长，从远端截断
    if #prefix + #suffix > config.max_context_chars then
        local excess = #prefix + #suffix - config.max_context_chars
        if #prefix > #suffix then
            prefix = prefix:sub(excess + 1)
        else
            suffix = suffix:sub(1, #suffix - excess)
        end
    end
    
    return prefix, suffix
end

-- 构造 FIM Prompt（优化版）
local function get_fim_prompt()
    local bufnr = api.nvim_get_current_buf()
    local cursor = api.nvim_win_get_cursor(0)
    local row, col = cursor[1], cursor[2]

    local prefix_lines = api.nvim_buf_get_lines(bufnr, 0, row - 1, false)
    local current_line = api.nvim_buf_get_lines(bufnr, row - 1, row, false)[1] or ""
    table.insert(prefix_lines, current_line:sub(1, col))

    local suffix_lines = {}
    local suffix_of_current_line = current_line:sub(col + 1)
    if suffix_of_current_line ~= "" then
        table.insert(suffix_lines, suffix_of_current_line)
    end
    local lines_after = api.nvim_buf_get_lines(bufnr, row, -1, false)
    vim.list_extend(suffix_lines, lines_after)

    local prefix = table.concat(prefix_lines, "\n")
    local suffix = table.concat(suffix_lines, "\n")
    
    -- ✅ 应用智能截断
    prefix, suffix = truncate_context(prefix, suffix)
    debug("截断后上下文大小: prefix=%d chars, suffix=%d chars", #prefix, #suffix)

    -- ✅ 简化 memory_context，只显示数量
    local memory_context = ""
    if #completion_memory > 0 then
        memory_context = string.format("Previous completions (%d items):\n", #completion_memory)
        for i, mem in ipairs(completion_memory) do
            memory_context = memory_context .. string.format("- [%d] %s\n", i, mem:sub(1, 30):gsub("\n", " ") .. "...")
        end
        memory_context = memory_context .. "\n"
    end

    local prompt = string.format(
        "%sComplete the following code. The code before <cursor> is the prefix, and the code after <cursor> is the suffix. Provide only the code that should go in place of <cursor>.\n\n<PREFIX>\n%s\n</PREFIX>\n\n<SUFFIX>\n%s\n</SUFFIX>",
        memory_context,
        prefix,
        suffix
    )
    return prompt
end


-- 发起补全请求 (Request completion)
local function request_completion(prompt, on_result_callback, filetype)  -- ✅ 增加 filetype 参数
    if not config.enabled then
        debug("FIM补全功能已禁用")
        on_result_callback({})
        return
    end

    --	debug("触发FIM补全 (文件类型: %s)", filetype)  -- ✅ 使用传入的 filetype
    --	debug("准备请求补全，prompt长度: %d", #prompt)
    --	debug("发送的 Prompt:\n%s", prompt)

    local curl = require("plenary.curl")

    local body = {
        model = config.model,
        messages = {
            {
                role = "system",
                content = "You are an expert code completion assistant. Your task is to fill in the middle of a given code snippet. You will be given a prefix and a suffix. Respond only with the code that should be inserted between them. Do not include any explanations or the prefix/suffix themselves."
            },
            {
                role = "user",
                content = prompt
            }
        },
        max_tokens = config.max_tokens,
        temperature = config.temperature,
    }

    curl.post(config.endpoint, {
        body = vim.json.encode(body),  -- ✅ 使用 vim.json.encode
        headers = {
            ["Content-Type"] = "application/json",
        },
        callback = function(response)
            if response and response.status == 200 then
                debug("请求成功，状态码: %d", response.status)
                local data = vim.json.decode(response.body)  -- ✅ 使用 vim.json.decode
                local text = data.choices and data.choices[1] and data.choices[1].message and data.choices[1].message.content or ""
                debug("收到补全内容: %s", tostring(text))

                if text and text ~= "" then
                    add_to_memory(text)
                    debug("已添加到记忆，当前记忆大小: %d", #completion_memory)
                    on_result_callback({ text })
                else
                    on_result_callback({})
                end
            else
                log(string.format("请求失败: 状态码=%s, 响应=%s",
                    response and response.status or "N/A", response and response.body or "无响应"),
                    vim.log.levels.ERROR)
                on_result_callback({})
            end
        end,
    })
end

-- =========================================================================
-- NVIM-CMP 主函数
-- =========================================================================
function M.complete(params, callback)
    debug("M.complete 被 nvim-cmp 调用")
    
    local current_filetype = vim.bo.filetype  -- ✅ 在异步前捕获 filetype
    
    local prompt = get_fim_prompt()
    request_completion(prompt, function(completions)
        if not completions or #completions == 0 then
            callback({})
            return
        end

        local cmp_items = {}
        for _, text in ipairs(completions) do
            table.insert(cmp_items, {
                label = "[FIM] " .. text:gsub("\n", " "):sub(1, 50),
                kind = vim.lsp.protocol.CompletionItemKind.Text,
                insertText = text,
                insertTextFormat = vim.lsp.protocol.InsertTextFormat.Snippet,
                detail = "FIM Completion (Local LLM)",
                documentation = {
                    kind = "markdown",
                    value = "```" .. (current_filetype or "") .. "\n" .. text .. "\n```"  -- ✅ 使用捕获的 filetype
                },
                user_data = {
                    source = "fim-plugin",
                }
            })
        end

        callback({ items = cmp_items, isIncomplete = false })
    end, current_filetype)  -- ✅ 传递 filetype
end

function M.clear_memory()
    completion_memory = {}
    print("FIM completion memory cleared")
end

function M.show_memory()
    if #completion_memory == 0 then
        print("No completion memory")
        return
    end

    print("FIM Completion Memory (" .. #completion_memory .. "/" .. config.memory_size .. "):")
    for i, memory in ipairs(completion_memory) do
        print(i .. ": " .. string.sub(memory, 1, 50) .. "...")
    end
end

return M
