# FIM Code Completion Plugin

A Neovim plugin that provides AI-powered Fill-in-Middle (FIM) code completion using a language model endpoint.

## Features

- Fill-in-Middle (FIM) code completion
- Context-aware suggestions with intelligent truncation
- Memory of previous completions
- Configurable endpoint and parameters
- Integration with nvim-cmp

## Installation

Use your favorite Neovim package manager to install this plugin.

### Using packer.nvim

```lua
use({
    "your-username/fim-completion",
    config = function()
        require("fim-completion").setup({
            -- Your configuration here
        })
    end
})
```

### Using lazy.nvim

```lua
{
    "your-username/fim-completion",
    config = function()
        require("fim-completion").setup({
            -- Your configuration here
        })
    end
}
```

## Configuration

You can configure the plugin by calling the setup function:

```lua
require("fim-completion").setup({
    enabled = true,
    endpoint = "http://localhost:1234/v1/chat/completions",
    model = "qwen2.5-coder-3b-instruct-mlx",
    max_tokens = 100,
    temperature = 0.2,
    context_window = 4096,
    memory_size = 3,
    max_context_lines = 50,
    max_context_chars = 2000,
    -- Enable debug logging
    fim_debug = false,
})
```

## Usage

The plugin integrates with nvim-cmp to provide AI-powered completions. Simply start typing in supported file types to see FIM suggestions.

### Setting up nvim-cmp

Add the source to your nvim-cmp configuration:

```lua
local cmp = require('cmp')
cmp.register_source('fim_completion', require('fim-completion.cmp_source').new())
cmp.setup({
    sources = {
        { name = 'fim-completion' },
        -- Other sources...
        experimental = {
            ghost_text = {
                enabled = true,
                hl_group = 'Comment', -- 或使用 'CmpGhostText'
            }
        },
    },
})
```

### Commands

- `:lua require("fim-completion").clear_memory()` - Clear the completion memory
- `:lua require("fim-completion").show_memory()` - Show the current completion memory

## Requirements

- Neovim 0.8+
- A running language model endpoint that supports the OpenAI Chat Completions API format
- nvim-cmp for completion integration
- plenary.nvim for HTTP requests

## Debugging

Enable debug logging to see detailed information about the completion process:

```lua
-- Set this before setup
vim.g.fim_debug = true
require("fim-completion").setup({...})
```

## License

MIT
