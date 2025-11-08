# AI Code Completion Plugin

A Neovim plugin that provides AI-powered code completion using a language model endpoint.

## Features

- AI-based code completion
- Context-aware suggestions
- Memory of previous completions
- Configurable endpoint and parameters

## Installation

Use your favorite Neovim package manager to install this plugin.

### Using packer.nvim

```lua
use({
    "your-username/your-plugin-name",
    config = function()
        require("your-plugin-name").setup({
            -- Your configuration here
        })
    end
})
```

### Using lazy.nvim

```lua
{
    "your-username/your-plugin-name",
    config = function()
        require("your-plugin-name").setup({
            -- Your configuration here
        })
    end
}
```

## Configuration

You can configure the plugin by calling the setup function:

```lua
require("completion").setup({
    enabled = true,
    endpoint = "http://localhost:8080/v1/chat/completions",
    -- Add other configuration options here
})
```

## Usage

The plugin integrates with Neovim's built-in LSP client to provide completions. Simply start typing in supported file types to see AI-powered suggestions.

### Commands

- `:CompletionClearMemory` - Clear the completion memory
- `:CompletionShowMemory` - Show the current completion memory

## Requirements

- Neovim 0.8+
- A running language model endpoint that supports the OpenAI Chat Completions API format

## License

MIT
