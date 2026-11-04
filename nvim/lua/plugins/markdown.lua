-- lua/plugins/markdown.lua
return {
  -- ==================== Markdown 渲染插件 ====================
  {
    "MeanderingProgrammer/render-markdown.nvim",
    dependencies = {
      "nvim-treesitter/nvim-treesitter",
    },
    ft = { "markdown" },
    cmd = { "RenderMarkdown" },
    opts = {
      -- ==================== 代码块渲染 ====================
      code = {
        enabled = true,
        sign = true,
        width = "block",
        right_pad = 1,
        highlight = "RenderMarkdownCode",
      },

      -- ==================== 标题渲染 ====================
      heading = {
        enabled = true,
        sign = true,
        icons = { "󰲡 ", "󰲣 ", "󰲥 ", "󰲧 ", "󰲩 ", "󰲫 " },
        width = "block",
        right_pad = 1,
        sign_highlight = "RenderMarkdownHeadingSign",
      },

      -- ==================== 列表渲染 ====================
      bullet = {
        enabled = true,
        sign = true,
        icons = { "•", "◦", "▪" },
        highlight = "RenderMarkdownBullet",
      },

      -- ==================== 复选框渲染 ====================
      checkbox = {
        enabled = true,
        icons = {
          checked = "󰱒 ",
          unchecked = "󰄱 ",
        },
        highlight = "RenderMarkdownCheckbox",
      },

      -- ==================== 引用块渲染 ====================
      quote = {
        enabled = true,
        sign = true,
        icon = "│",
        highlight = "RenderMarkdownQuote",
      },

      -- ==================== 分隔线渲染 ====================
      horizontal_rule = {
        enabled = true,
        style = "─",
        highlight = "RenderMarkdownRule",
      },

      -- ==================== 表格渲染 ====================
      table = {
        enabled = true,
        style = "round",
      },

      -- ==================== 链接渲染 ====================
      link = {
        enabled = true,
        icon = "",
        highlight = "RenderMarkdownLink",
      },

      -- ==================== 图片渲染 ====================
      image = {
        enabled = true,
        icon = "",
        highlight = "RenderMarkdownImage",
      },

      -- ==================== 内联代码渲染 ====================
      inline_code = {
        enabled = true,
        highlight = "RenderMarkdownInlineCode",
      },

      -- ==================== Callout 支持 (提示框) ====================
      callout = {
        enabled = true,
        icons = {
          note = "󰋽",
          tip = "󰌶",
          important = "󰅾",
          warning = "󰀪",
          caution = "󰳦",
        },
        highlight = "RenderMarkdownCallout",
      },

      -- ==================== 性能配置 ====================
      performance = {
        async = true,
        defer = 30,
        min_buffer_lines = 100,
      },

      -- ==================== 窗口配置 ====================
      window = {
        auto = true,
        max_buffer_lines = 5000,
      },
    },
  },

  {
    "MeanderingProgrammer/render-markdown.nvim",
    config = function()
      -- 标题高亮
      vim.api.nvim_set_hl(0, "RenderMarkdownH1", { fg = "#e06c75", bg = "#3e4452", bold = true })
      vim.api.nvim_set_hl(0, "RenderMarkdownH2", { fg = "#e5c07b", bg = "none", bold = true })
      vim.api.nvim_set_hl(0, "RenderMarkdownH3", { fg = "#98c379", bg = "none", bold = true })
      vim.api.nvim_set_hl(0, "RenderMarkdownH4", { fg = "#56b6c2", bg = "none", bold = true })
      vim.api.nvim_set_hl(0, "RenderMarkdownH5", { fg = "#61afef", bg = "none", bold = true })
      vim.api.nvim_set_hl(0, "RenderMarkdownH6", { fg = "#c678dd", bg = "none", bold = true })

      -- 标题符号高亮
      vim.api.nvim_set_hl(0, "RenderMarkdownHeadingSign", { fg = "#c678dd", bg = "none", bold = true })

      -- 列表和引用
      vim.api.nvim_set_hl(0, "RenderMarkdownBullet", { fg = "#c678dd", bg = "none" })
      vim.api.nvim_set_hl(0, "RenderMarkdownQuote", { fg = "#6b7a8f", bg = "none", italic = true })
      vim.api.nvim_set_hl(0, "RenderMarkdownRule", { fg = "#6b7a8f", bg = "none" })

      -- 链接和图片
      vim.api.nvim_set_hl(0, "RenderMarkdownLink", { fg = "#61afef", bg = "none", underline = true })
      vim.api.nvim_set_hl(0, "RenderMarkdownImage", { fg = "#d19a66", bg = "none" })

      -- 代码块
      vim.api.nvim_set_hl(0, "RenderMarkdownCode", { fg = "#abb2bf", bg = "#2c313a" })
      vim.api.nvim_set_hl(0, "RenderMarkdownInlineCode", { fg = "#98c379", bg = "#2c313a" })

      -- Checkbox
      vim.api.nvim_set_hl(0, "RenderMarkdownChecked", { fg = "#98c379", bg = "none" })
      vim.api.nvim_set_hl(0, "RenderMarkdownUnchecked", { fg = "#6b7a8f", bg = "none" })

      -- Callout
      vim.api.nvim_set_hl(0, "RenderMarkdownCallout", { fg = "#61afef", bg = "#2c313a", italic = true })

      -- Table Mode
      vim.api.nvim_set_hl(0, "TableModeSeparator", { fg = "#6b7a8f", bg = "none" })
      vim.api.nvim_set_hl(0, "TableModeHeader", { fg = "#e5c07b", bg = "none", bold = true })
    end,
  },

  -- ==================== Markdown 表格编辑 ====================
  {
    "dhruvasagar/vim-table-mode",
    ft = { "markdown" },
    cmd = { "TableModeToggle", "TableModeRealign" },
    init = function()
      vim.g.table_mode_auto_align = 1
      vim.g.table_mode_header_higlight = 1
      vim.g.table_mode_delimiter = "|"
      vim.g.table_mode_vertical_align = 1
    end,
  },

  -- ==================== Markdown 目录生成 ====================
  {
    "mzlogin/vim-markdown-toc",
    ft = { "markdown" },
    cmd = { "GenTocGFM", "GenTocRedcarpet", "GenTocGitLab" },
    init = function()
      vim.g.vmt_auto_update_on_save = 0
      vim.g.vmt_set_cursor = 1
      vim.g.vmt_dont_insert_fence = 0
      vim.g.vmt_title_prefix = ""
      vim.g.vmt_list_indent = "  "
      vim.g.vmt_max_toclevel = 6
      vim.g.vmt_fence_text = "TOC"
      vim.g.vmt_fence_closing_text = "/TOC"
    end,
  },

  -- ==================== Markdown 语法高亮 ====================
  {
    "preservim/vim-markdown",
    ft = { "markdown" },
    init = function()
      vim.g.vim_markdown_folding_disabled = 1
      vim.g.vim_markdown_conceal = 0
      vim.g.vim_markdown_conceal_code_blocks = 0
      vim.g.vim_markdown_frontmatter = 1
      vim.g.vim_markdown_toc_autofit = 1
      vim.g.vim_markdown_auto_insert_bullets = 1
      vim.g.vim_markdown_new_list_item_indent = 2
      vim.g.vim_markdown_strikethrough = 1
      vim.g.vim_markdown_math = 1
      vim.g.vim_markdown_footnotes = 1
      vim.g.vim_markdown_emoji = 1
      vim.g.vim_markdown_lists = 1
    end,
  },
}
