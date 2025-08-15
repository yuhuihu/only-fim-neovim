local completion = require("fim-completion.completion")

-- 自动附加到 LSP 客户端上
vim.api.nvim_create_autocmd("LspAttach", {
  callback = function(args)
    local bufnr = args.buf
    local client = vim.lsp.get_client_by_id(args.data.client_id)
    if client then
      completion.attach_fim_completion(client, bufnr)
    end
  end,
})

-- 创建用户命令
vim.api.nvim_create_user_command('FIMClearMemory', function()
  completion.clear_memory()
end, {})

vim.api.nvim_create_user_command('FIMShowMemory', function()
  completion.show_memory()
end, {})

-- 添加补全完成检测
vim.api.nvim_create_autocmd("CompleteDone", {
    callback = function()
        local completed_item = vim.v.completed_item
        if completed_item and completed_item.user_data and completed_item.user_data.source == "fim-plugin" then
            print("[FIM] 检测到插件触发的补全完成")
        end
    end
})

return completion
