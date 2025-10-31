-- fim-completion/lua/fim-completion/completion.lua

local M = {}

local api = vim.api
local fn = vim.fn

-- 日志工具函数 (Logging utilities - no changes needed)
local function log(msg, level)
    level = level or vim.log.levels.INFO
    vim.notify("[FIM] " .. msg, level, {
        title = "FIM Completion"
    })
end

local function debug(...)
    if vim.g.fim_debug then
        log(string.format(...), vim.log.levels.DEBUG)
    end
end

-- 默认配置 (Default config - no changes needed)
local config = {
    endpoint = "http://localhost:1234/v1/chat/completions",
    model = "qwen2.5-coder-3b-instruct-mlx",
    max_tokens = 100,
    temperature = 0.2,
    context_window = 4096,
    memory_size = 8,
    enabled = true,
}

local completion_memory = {}

-- 设置配置 (Setup function - no changes needed)
function M.setup(opts)
    config = vim.tbl_deep_extend("force", config, opts or {})
    log(string.format("配置已更新: endpoint=%s, model=%s", config.endpoint, config.model))
end

-- 添加到记忆队列 (Add to memory - no changes needed)
local function add_to_memory(text)
    table.insert(completion_memory, 1, text)
    if #completion_memory > config.memory_size then
        table.remove(completion_memory)
    end
end

-- 构造 FIM Prompt (Get FIM prompt - REVISED)
local function get_fim_prompt()
    local bufnr = api.nvim_get_current_buf()
    local cursor = api.nvim_win_get_cursor(0)
    local row, col = cursor[1], cursor[2] -- row is 1-based, col is 0-based

    -- Correctly get prefix: all lines before the cursor line + part of the current line
    local prefix_lines = api.nvim_buf_get_lines(bufnr, 0, row - 1, false)
    local current_line = api.nvim_buf_get_lines(bufnr, row - 1, row, false)[1] or ""
    table.insert(prefix_lines, current_line:sub(1, col))

    -- Correctly get suffix: part of the current line + all lines after
    local suffix_lines = {}
    local suffix_of_current_line = current_line:sub(col + 1)
    if suffix_of_current_line ~= "" then
        table.insert(suffix_lines, suffix_of_current_line)
    end
    local lines_after = api.nvim_buf_get_lines(bufnr, row, -1, false)
    vim.list_extend(suffix_lines, lines_after)

    local prefix = table.concat(prefix_lines, "\n")
    local suffix = table.concat(suffix_lines, "\n")

    local memory_context = ""
    if #completion_memory > 0 then
        memory_context = "Here are some previous completions for context:\n" .. table.concat(completion_memory, "\n---\n") .. "\n\n"
    end

    -- Construct a natural language prompt for a chat model
    local prompt = string.format(
        "%sComplete the following code. The code before <cursor> is the prefix, and the code after <cursor> is the suffix. Provide only the code that should go in place of <cursor>.\n\n<PREFIX>\n%s\n</PREFIX>\n\n<SUFFIX>\n%s\n</SUFFIX>",
        memory_context,
        prefix,
        suffix
    )
    return prompt
end


-- 发起补全请求 (Request completion - modified to use the cmp callback and new prompt)
local function request_completion(prompt, on_result_callback)
    if not config.enabled then
        debug("FIM补全功能已禁用")
        on_result_callback({})
        return
    end

    local filetype = vim.bo.filetype
    debug("触发FIM补全 (文件类型: %s)", filetype)
    debug("准备请求补全，prompt长度: %d", #prompt)
    debug("发送的 Prompt:\n%s", prompt) -- Log the full prompt for debugging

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
        -- The stop tokens are no longer needed with the new prompt format
        -- stop = { "<PRE>", "<SUF>", "<MID>", "</MEMORY>" },
    }

    curl.post(config.endpoint, {
        body = vim.fn.json_encode(body),
        headers = {
            ["Content-Type"] = "application/json",
        },
        callback = function(response)
            if response and response.status == 200 then
                debug("请求成功，状态码: %d", response.status)
                local data = vim.fn.json_decode(response.body)
                local text = data.choices and data.choices[1] and data.choices[1].message and data.choices[1].message.content or ""
                debug("收到补全内容: %s", string.sub(text, 1, 50) .. (#text > 50 and "..." or ""))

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
-- NEW FUNCTION FOR NVIM-CMP
-- =========================================================================
function M.complete(params, callback)
    debug("M.complete 被 nvim-cmp 调用") -- Added debug log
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
                    value = "```" .. (vim.bo.filetype or "") .. "\n" .. text .. "\n```"
                },
                user_data = {
                    source = "fim-plugin",
                }
            })
        end

        callback({ items = cmp_items, isIncomplete = false })
    end)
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
