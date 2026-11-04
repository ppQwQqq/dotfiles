-- lua/plugins/treesitter.lua
return {
  -- ==================== Tree-sitter 核心插件 ====================
  {
    "nvim-treesitter/nvim-treesitter",
    build = ":TSUpdate",
    event = { "BufReadPost", "BufNewFile" },
    dependencies = {
      "windwp/nvim-ts-autotag",
    },
    config = function()
      local disabled_buftypes = {
        nofile = true,
        prompt = true,
        quickfix = true,
        terminal = true,
      }

      local disabled_filetypes = {
        [""] = true,
        lazy = true,
        mason = true,
        notify = true,
        noice = true,
        trouble = true,
        -- Neovim 0.12 built-in vim query uses deprecated @operator
        vim = true,
      }

      local function should_disable_treesitter(_, buf)
        local name = vim.api.nvim_buf_get_name(buf)
        local ok, stats = pcall(vim.loop.fs_stat, name)
        if ok and stats and stats.size > 200 * 1024 then
          return true
        end

        local bo = vim.bo[buf]
        return disabled_buftypes[bo.buftype] or disabled_filetypes[bo.filetype] or false
      end

      -- ==================== 主配置 ====================
      require("nvim-treesitter").setup({
        -- ==================== 语言支持 ====================
        ensure_installed = {
          -- 核心语言
          "c",
          "cpp",
          "cuda",
          "lua",
          "python",
          "bash",
          "asm",
          "haskell",
          "cmake",
          "make",
          "vim",
          "vimdoc",

          -- 标记语言
          "markdown",
          "markdown_inline",
          "html",
          "css",
          "json",
          "yaml",
          "toml",

          -- 其他
          "gitignore",
          "gitcommit",
          "diff",
          "query",
          "regex",
        },

        -- ==================== 语法高亮 ====================
        highlight = {
          enable = true,
          disable = should_disable_treesitter,
          additional_vim_regex_highlighting = false,
        },

        -- ==================== 缩进 ====================
        indent = {
          enable = true,
          disable = { "python" }, -- Python 使用自身缩进
        },

        -- ==================== 自动标签 ====================
        autotag = {
          enable = true,
          enable_rename = true,
          enable_move = true,
          filetypes = {
            "html",
            "xml",
            "javascript",
            "typescript",
            "tsx",
            "jsx",
            "svelte",
            "vue",
          },
        },

        -- query_linter/refactor/playground are intentionally not enabled here.
        -- They are deprecated or fragile with newer Neovim Tree-sitter runtime.
      })

      -- Neovim 0.12 can trip old nvim-treesitter Markdown injection
      -- predicates on fenced code blocks. Keep Markdown parsing enabled, but
      -- avoid injected language trees until nvim-treesitter catches up.
      vim.treesitter.query.set("markdown", "injections", "")

      -- ==================== 高亮配置 ====================
      vim.api.nvim_set_hl(0, "@comment", { fg = "#5c6370", italic = true })
      vim.api.nvim_set_hl(0, "@string", { fg = "#98c379" })
      vim.api.nvim_set_hl(0, "@string.special", { fg = "#d19a66" })
      vim.api.nvim_set_hl(0, "@number", { fg = "#d19a66" })
      vim.api.nvim_set_hl(0, "@boolean", { fg = "#d19a66" })
      vim.api.nvim_set_hl(0, "@keyword", { fg = "#c678dd" })
      vim.api.nvim_set_hl(0, "@keyword.function", { fg = "#c678dd", bold = true })
      vim.api.nvim_set_hl(0, "@keyword.return", { fg = "#c678dd", bold = true })
      vim.api.nvim_set_hl(0, "@function", { fg = "#61afef" })
      vim.api.nvim_set_hl(0, "@function.call", { fg = "#61afef" })
      vim.api.nvim_set_hl(0, "@function.method", { fg = "#61afef" })
      vim.api.nvim_set_hl(0, "@function.method.call", { fg = "#61afef" })
      vim.api.nvim_set_hl(0, "@parameter", { fg = "#e06c75" })
      vim.api.nvim_set_hl(0, "@variable", { fg = "#e06c75" })
      vim.api.nvim_set_hl(0, "@variable.member", { fg = "#d19a66" })
      vim.api.nvim_set_hl(0, "@type", { fg = "#e5c07b" })
      vim.api.nvim_set_hl(0, "@type.builtin", { fg = "#e5c07b", italic = true })
      vim.api.nvim_set_hl(0, "@type.qualifier", { fg = "#c678dd" })
      vim.api.nvim_set_hl(0, "@type.definition", { fg = "#e5c07b", bold = true })
      vim.api.nvim_set_hl(0, "@storageclass", { fg = "#c678dd" })
      vim.api.nvim_set_hl(0, "@constant", { fg = "#d19a66" })
      vim.api.nvim_set_hl(0, "@constant.builtin", { fg = "#d19a66", bold = true })
      vim.api.nvim_set_hl(0, "@constant.macro", { fg = "#d19a66" })
      vim.api.nvim_set_hl(0, "@macro", { fg = "#c678dd" })
      vim.api.nvim_set_hl(0, "@macro.builtin", { fg = "#c678dd" })
      vim.api.nvim_set_hl(0, "@operator", { fg = "#56b6c2" })
      vim.api.nvim_set_hl(0, "@punctuation", { fg = "#abb2bf" })
      vim.api.nvim_set_hl(0, "@punctuation.bracket", { fg = "#abb2bf" })
      vim.api.nvim_set_hl(0, "@punctuation.delimiter", { fg = "#abb2bf" })
      vim.api.nvim_set_hl(0, "@punctuation.special", { fg = "#abb2bf" })
      vim.api.nvim_set_hl(0, "@namespace", { fg = "#e5c07b" })
      vim.api.nvim_set_hl(0, "@label", { fg = "#61afef" })
      vim.api.nvim_set_hl(0, "@include", { fg = "#c678dd" })
      vim.api.nvim_set_hl(0, "@exception", { fg = "#e06c75" })
      vim.api.nvim_set_hl(0, "@conditional", { fg = "#c678dd" })
      vim.api.nvim_set_hl(0, "@repeat", { fg = "#c678dd" })
      vim.api.nvim_set_hl(0, "@debug", { fg = "#c678dd" })
      vim.api.nvim_set_hl(0, "@preproc", { fg = "#c678dd" })
      vim.api.nvim_set_hl(0, "@define", { fg = "#c678dd" })
      vim.api.nvim_set_hl(0, "@attribute", { fg = "#c678dd" })
      vim.api.nvim_set_hl(0, "@property", { fg = "#e06c75" })
      vim.api.nvim_set_hl(0, "@field", { fg = "#d19a66" })
      vim.api.nvim_set_hl(0, "@enum", { fg = "#e5c07b" })
      vim.api.nvim_set_hl(0, "@enumMember", { fg = "#d19a66" })
      vim.api.nvim_set_hl(0, "@class", { fg = "#e5c07b" })
      vim.api.nvim_set_hl(0, "@struct", { fg = "#e5c07b" })
      vim.api.nvim_set_hl(0, "@union", { fg = "#e5c07b" })
      vim.api.nvim_set_hl(0, "@interface", { fg = "#e5c07b" })
      vim.api.nvim_set_hl(0, "@module", { fg = "#e5c07b" })
      vim.api.nvim_set_hl(0, "@error", { fg = "#e06c75", undercurl = true })
      vim.api.nvim_set_hl(0, "@warning", { fg = "#e5c07b", undercurl = true })
      vim.api.nvim_set_hl(0, "@todo", { fg = "#d19a66", bold = true })
      vim.api.nvim_set_hl(0, "@note", { fg = "#61afef", bold = true })

      -- ==================== 自动命令 ====================
      -- C/C++ STL 类型高亮
      vim.api.nvim_create_autocmd("BufEnter", {
        pattern = { "*.cpp", "*.hpp", "*.h", "*.cc", "*.cxx", "*.cu" },
        callback = function()
          vim.cmd([[
						syntax keyword cppSTLtype optional any variant
						syntax keyword cppSTLtype string_view unique_ptr shared_ptr weak_ptr
						syntax keyword cppSTLtype function tuple pair array vector list deque
						syntax keyword cppSTLtype map unordered_map set unordered_set
						syntax keyword cppSTLtype queue stack priority_queue
					]])
        end,
        desc = "Add C++ STL Type Highlights",
      })

      -- CUDA 特定高亮
      vim.api.nvim_create_autocmd("BufEnter", {
        pattern = { "*.cu", "*.cuh" },
        callback = function()
          vim.cmd([[
						syntax keyword cudaKeyword __global__ __device__ __host__ __shared__ __constant__
						syntax keyword cudaKeyword __forceinline__ __noinline__ __restrict__
						syntax keyword cudaType dim3 cudaError_t cudaStream_t cudaEvent_t
					]])
        end,
        desc = "Add CUDA Keyword Highlights",
      })
    end,
  },

    -- ==================== Tree-sitter 文本对象 ====================
  {
    "nvim-treesitter/nvim-treesitter-textobjects",
    dependencies = "nvim-treesitter/nvim-treesitter",
    event = { "BufReadPost", "BufNewFile" },
    -- textobjects config is merged into the main nvim-treesitter setup() above
  },

  -- ==================== Tree-sitter 上下文 ====================
  {
    "nvim-treesitter/nvim-treesitter-context",
    dependencies = "nvim-treesitter/nvim-treesitter",
    event = { "BufReadPost", "BufNewFile" },
    opts = {
      enable = true,
      max_lines = 3,         -- 最大显示行数
      min_window_height = 10, -- 最小窗口高度
      line_numbers = true,   -- 显示行号
      multiline_threshold = 20, -- 多行阈值
      trim_scope = "outer",  -- 修剪范围
      mode = "cursor",       -- 显示模式：cursor, top
      priority = 100,        -- 优先级
      separator = nil,       -- 分隔符
      zindex = 20,           -- Z 索引
    },
  },

  -- ==================== 彩虹括号 ====================
  {
    "HiPhish/rainbow-delimiters.nvim",
    dependencies = "nvim-treesitter/nvim-treesitter",
    event = { "BufReadPost", "BufNewFile" },
    config = function()
      local rainbow = require("rainbow-delimiters")
      vim.g.rainbow_delimiters = {
        strategy = {
          [""] = rainbow.strategy["global"],
        },
        query = {
          [""] = "rainbow-delimiters",
        },
        highlight = {
          "RainbowDelimiterRed",
          "RainbowDelimiterYellow",
          "RainbowDelimiterBlue",
          "RainbowDelimiterOrange",
          "RainbowDelimiterGreen",
          "RainbowDelimiterViolet",
          "RainbowDelimiterCyan",
        },
      }
    end,
  },
}
