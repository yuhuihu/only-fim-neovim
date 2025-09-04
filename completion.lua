local M = {}

local api = vim.api
local fn = vim.fn

-- 日志工具函数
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

-- 默认配置
local config = {
    endpoint = "http://localhost:1234/v1/chat/completions",
    model = "qwen2.5-coder-3b-instruct-mlx",
    max_tokens = 100,
    temperature = 0.2,
    context_window = 4096, -- 模型上下文长度
    memory_size = 8,       -- 记忆大小
    enabled = true,
}

-- 补全记忆队列
local completion_memory = {}

-- 设置配置
function M.setup(opts)
    config = vim.tbl_deep_extend("force", config, opts or {})
    log(string.format("配置已更新: endpoint=%s, model=%s", config.endpoint, config.model))
end

-- 添加到记忆队列
local function add_to_memory(text)
    table.insert(completion_memory, 1, text)
    if #completion_memory > config.memory_size then
        table.remove(completion_memory)
    end
end

-- 构造 FIM Prompt（前缀 + 后缀 + 记忆上下文）
local function get_fim_prompt()
    local bufnr = api.nvim_get_current_buf()
    local cursor = api.nvim_win_get_cursor(0)
    local row, col = cursor[1] - 1, cursor[2]

    local lines = api.nvim_buf_get_lines(bufnr, 0, -1, false)
    local prefix_lines = { unpack(lines, 1, row) }
    prefix_lines[#prefix_lines] = prefix_lines[#prefix_lines]:sub(1, col)

    local suffix_lines = { unpack(lines, row + 1) }
    if col < #lines[row + 1] then
        table.insert(suffix_lines, 1, lines[row + 1]:sub(col + 1))
    end

    local prefix = table.concat(prefix_lines, "\n")
    local suffix = table.concat(suffix_lines, "\n")

    -- 添加记忆上下文
    local memory_context = ""
    if #completion_memory > 0 then
        memory_context = "\n<MEMORY>\n" .. table.concat(completion_memory, "\n---\n") .. "\n</MEMORY>\n"
    end

    -- 使用标准 FIM 格式
    return "<PRE>" .. memory_context .. prefix .. "<SUF>" .. suffix .. "<MID>"
end

-- 发起补全请求
local function request_completion(prompt, on_result)
    if not config.enabled then
        log("补全功能已禁用", vim.log.levels.WARN)
        on_result(nil)
        return
    end
    
    -- 添加文件类型调试信息
    local filetype = vim.bo.filetype
    debug("触发FIM补全 (文件类型: %s)", filetype)

    debug("准备请求补全，prompt长度: %d", #prompt)
    local curl = require("plenary.curl")

    local body = {
        model = config.model,
        messages = {
            {
                role = "system",
                content = "You are a FIM (Fill-In-the-Middle) assistant.  The user will provide a text snippet that contains a special <FILL> token. Your only job is to replace <FILL> with the most plausible continuation that makes the entire snippet coherent and complete.  Return **only** the replacement text, without repeating the prefix or suffix, and without any explanation."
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
    debug("请求体内容：%s", vim.inspect(body))
    debug("完整请求头：%s", vim.inspect({
        url = config.endpoint,
        headers = { ["Content-Type"] = "application/json" },
        body = body
    }))

    curl.post(config.endpoint, {
        body = vim.fn.json_encode(body),
        headers = {
            ["Content-Type"] = "application/json",
        },
        callback = function(response)
            if response.status == 200 then
                debug("请求成功，状态码: %d", response.status)
                local data = vim.fn.json_decode(response.body)
                local text = data.choices[1].message.content or ""
                debug("收到补全内容: %s", string.sub(text, 1, 50) .. (#text > 50 and "..." or ""))

                if text ~= "" then
                    add_to_memory(text)
                    debug("已添加到记忆，当前记忆大小: %d", #completion_memory)
                end
                on_result(text)
            else
                log(string.format("请求失败: 状态码=%d, 响应=%s",
                        response.status, response.body or "无响应"),
                    vim.log.levels.ERROR)
                on_result(nil)
            end
        end,
    })
end

-- 注册补全源
function M.attach_fim_completion(client, bufnr)
    if not config.enabled then
        log("补全功能已禁用，跳过挂载", vim.log.levels.WARN)
        return
    end

    log(string.format("正在为缓冲区 %d 挂载 FIM 补全 (客户端: %s)",
        bufnr, client.name))

    -- 注册补全源
    vim.lsp.completion.enable(true, client.id, bufnr, {
        autocomplete = true,
        trigger_characters = { "." },
    })

    -- 保存原始处理函数
    local orig_handler = vim.lsp.handlers["textDocument/completion"]

    -- 重写补全函数
    vim.lsp.handlers["textDocument/completion"] = function(err, result, ctx, config_)
        -- 先调用原始处理函数
        if orig_handler then
            orig_handler(err, result, ctx, config_)
        end


        local prompt = get_fim_prompt()
        request_completion(prompt, function(completion_text)
            if completion_text and completion_text ~= "" then
                local item = {
                    label = "[FIM] " .. string.sub(completion_text, 1, 20) .. "...",
                    user_data = {
                        source = "fim-plugin",
                        timestamp = os.time()
                    },
                    kind = 1, -- Text
                    detail = "FIM Completion (Local LLM)",
                    documentation = {
                        kind = "markdown",
                        value = "```text\n" .. completion_text .. "\n```"
                    },
                    insertText = completion_text,
                    insertTextFormat = 2, -- Snippet
                    sortText = "0000",    -- 优先显示
                }

                -- 创建新的补全结果
                local new_result = {
                    isIncomplete = false,
                    items = result and result.items or {}
                }

                -- 添加 FIM 补全项
                table.insert(new_result.items, 1, item) -- 插入到最前面

                -- 调用处理函数显示结果
                if orig_handler then
                    orig_handler(err, new_result, ctx, config_)
                end
            end
        end)
    end
end

-- 清空记忆
function M.clear_memory()
    completion_memory = {}
    print("FIM completion memory cleared")
end

-- 显示记忆内容
function M.check_completion_source()
    local completed_item = vim.v.completed_item
    if not completed_item then
        print("没有找到最近完成的补全项")
        return
    end
    
    if completed_item.user_data and completed_item.user_data.source == "fim-plugin" then
        print("最后一次补全来自FIM插件")
    else
        print("最后一次补全来自其他来源 (可能是LSP)")
    end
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
