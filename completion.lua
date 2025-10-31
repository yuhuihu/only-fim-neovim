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

-- 构造 FIM Prompt (Get FIM prompt - no changes needed, but I made a small correction to unpack)
local function get_fim_prompt()
    local bufnr = api.nvim_get_current_buf()
    local cursor = api.nvim_win_get_cursor(0)
    local row, col = cursor[1], cursor[2] -- Use 1-based row for slicing

    local lines = api.nvim_buf_get_lines(bufnr, 0, -1, false)
    -- Correctly slice the lines up to the cursor row
    local prefix_lines = { unpack(lines, 1, row) }
    prefix_lines[#prefix_lines] = prefix_lines[#prefix_lines]:sub(1, col)

    -- Correctly slice the lines from the cursor row onwards
    local suffix_lines = {}
    if #lines > row then
      suffix_lines = { unpack(lines, row + 1) }
    end
    -- Add the rest of the current line to the suffix
    if col < #lines[row] then
        table.insert(suffix_lines, 1, lines[row]:sub(col + 1))
    end


    local prefix = table.concat(prefix_lines, "\n")
    local suffix = table.concat(suffix_lines, "\n")

    local memory_context = ""
    if #completion_memory > 0 then
        memory_context = "\n<MEMORY>\n" .. table.concat(completion_memory, "\n---\n") .. "\n</MEMORY>\n"
    end

    -- The prompt format looks good
    return "<PRE>" .. memory_context .. prefix .. "<SUF>" .. suffix .. "<MID>"
end


-- 发起补全请求 (Request completion - modified to use the cmp callback)
local function request_completion(prompt, on_result_callback)
    if not config.enabled then
        debug("FIM补全功能已禁用")
        on_result_callback({}) -- Return empty results
        return
    end

    local filetype = vim.bo.filetype
    debug("触发FIM补全 (文件类型: %s)", filetype)
    debug("准备请求补全，prompt长度: %d", #prompt)

    local curl = require("plenary.curl")

    local body = {
        model = config.model,
        messages = {
            {
                role = "system",
                content = "You are a FIM (Fill-In-the-Middle) assistant. The user will provide a text snippet that contains a special <FILL> token. Your only job is to replace <FILL> with the most plausible continuation that makes the entire snippet coherent and complete. Return **only** the replacement text, without repeating the prefix or suffix, and without any explanation."
            },
            {
                role = "user",
                content = prompt
            }
        },
        max_tokens = config.max_tokens,
        temperature = config.temperature,
        stop = { "<PRE>", "<SUF>", "<MID>", "</MEMORY>" },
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
                    -- Pass the result to the callback provided by nvim-cmp
                    on_result_callback({ text })
                else
                    on_result_callback({}) -- Return empty results
                end
            else
                log(string.format("请求失败: 状态码=%s, 响应=%s",
                    response and response.status or "N/A", response and response.body or "无响应"),
                    vim.log.levels.ERROR)
                on_result_callback({}) -- Return empty results
            end
        end,
    })
end

-- =========================================================================
-- NEW FUNCTION FOR NVIM-CMP
-- =========================================================================
-- This is the function that nvim-cmp will call.
-- `params` is provided by cmp, `callback` is how we send results back.
function M.complete(params, callback)
    local prompt = get_fim_prompt()
    request_completion(prompt, function(completions)
        if not completions or #completions == 0 then
            callback({}) -- Send empty table if no results
            return
        end

        -- Format the results for nvim-cmp
        local cmp_items = {}
        for _, text in ipairs(completions) do
            table.insert(cmp_items, {
                label = "[FIM] " .. text:gsub("\n", " "):sub(1, 50),
                kind = vim.lsp.protocol.CompletionItemKind.Text,
                insertText = text,
                insertTextFormat = vim.lsp.protocol.InsertTextFormat.Snippet, -- Allows for snippet features if any
                detail = "FIM Completion (Local LLM)",
                documentation = {
                    kind = "markdown",
                    value = "```" .. (vim.bo.filetype or "") .. "\n" .. text .. "\n```"
                },
                -- Add our user_data for tracking
                user_data = {
                    source = "fim-plugin",
                }
            })
        end

        -- Use the callback to send the formatted items back to nvim-cmp
        callback({ items = cmp_items, isIncomplete = false })
    end)
end


-- The rest of the functions are for user commands, no changes needed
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
