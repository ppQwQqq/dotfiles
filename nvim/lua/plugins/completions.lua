return {
  "hrsh7th/nvim-cmp",
  event = "InsertEnter",
  dependencies = {
    -- 补全源
    "hrsh7th/cmp-nvim-lsp",
    "hrsh7th/cmp-buffer",
    "hrsh7th/cmp-path",
    "hrsh7th/cmp-cmdline",
    "hrsh7th/cmp-nvim-lsp-signature-help",

    -- 代码片段引擎与源
    "L3MON4D3/LuaSnip",
    "saadparwaiz1/cmp_luasnip",
    "rafamadriz/friendly-snippets",

    -- 视觉与 UI
    "onsails/lspkind.nvim",
  },
  config = function()
    local cmp = require("cmp")
    local luasnip = require("luasnip")
    local lspkind = require("lspkind")
    local keymaps = require("core.keymaps")
    local cmp_disabled_filetypes = {
      "TelescopePrompt",
      "NvimTree",
      "alpha",
      "dashboard",
      "lazy",
      "mason",
      "noice",
      "notify",
      "toggleterm",
      "trouble",
    }

    -- 加载 VSCode 风格代码片段
    require("luasnip.loaders.from_vscode").lazy_load()

    -- ==================== 快捷键配置 ====================
    local mapping = keymaps.get_cmp_mappings(cmp, luasnip)

    -- ==================== 全局补全源配置 ====================
    local sources = cmp.config.sources({
      { name = "nvim_lsp",                priority = 1000 },
      { name = "nvim_lsp_signature_help", priority = 950 },
      { name = "luasnip",                 priority = 900 },
      { name = "path",                    priority = 700 },
      { name = "buffer",                  priority = 600, keyword_length = 3 },
    })

    -- ==================== 视觉与格式化配置 ====================
    local formatting = {
      format = lspkind.cmp_format({
        mode = "symbol_text",
        maxwidth = 60,
        ellipsis_char = "...",
        show_labelDetails = true,
        symbol_map = {
          TypeParameter = "󰊄",
          Variable = "",
          Parameter = "󰊕",
          Field = "",
          Property = "",
          EnumMember = "",
          Enum = "",
          Struct = "",
          Class = "",
          Interface = "",
          Function = "󰊕",
          Method = "󰊕",
        },
        before = function(entry, vim_item)
          -- 来源图标映射
          local source_icons = {
            nvim_lsp = " ",
            nvim_lsp_signature_help = " ",
            luasnip = " ",
            buffer = " ",
            path = " ",
          }

          -- 设置来源菜单标签
          vim_item.menu = ({
            nvim_lsp = "[LSP]",
            nvim_lsp_signature_help = "[SIG]",
            luasnip = "[SNIP]",
            buffer = "[BUF]",
            path = "[PATH]",
          })[entry.source.name]

          --  prepend 来源图标
          vim_item.kind = (source_icons[entry.source.name] or "") .. vim_item.kind
          return vim_item
        end,
      }),
    }

    -- ==================== 窗口 UI 配置 ====================
    local window = {
      completion = cmp.config.window.bordered({
        border = "rounded",
        winhighlight = "Normal:NormalFloat,FloatBorder:FloatBorder",
      }),
      documentation = cmp.config.window.bordered({
        border = "rounded",
        winhighlight = "Normal:NormalFloat,FloatBorder:FloatBorder",
      }),
    }

    -- ==================== 排序配置 (优化 C++ 符号优先级) ====================
    local sorting = {
      priority_weight = 2,
      comparators = {
        cmp.config.compare.offset,
        cmp.config.compare.exact,
        cmp.config.compare.score,
        cmp.config.compare.recently_used,
        cmp.config.compare.locality,
        cmp.config.compare.kind,
        cmp.config.compare.sort_text,
        cmp.config.compare.length,
        cmp.config.compare.order,
      },
    }

    -- ==================== 主配置组装 ====================
    cmp.setup({
      snippet = {
        expand = function(args)
          luasnip.lsp_expand(args.body)
        end,
      },
      mapping = mapping,
      sources = sources,
      formatting = formatting,
      window = window,
      sorting = sorting,
      enabled = function()
        local bt = vim.api.nvim_get_option_value("buftype", { buf = 0 })
        if bt == "prompt" or bt == "terminal" then
          return false
        end
        return not vim.tbl_contains(cmp_disabled_filetypes, vim.bo.filetype)
      end,
      performance = {
        debounce = 60,
        throttle = 30,
        fetching_timeout = 200,
      },
      -- 实验性功能 (仅保留稳定的 ghost_text)
      experimental = {
        ghost_text = {
          hl_group = "CmpGhostText",
        },
      },
      -- 确认行为
      confirmation = {
        default_behavior = cmp.ConfirmBehavior.Replace,
      },
      -- 补全行为
      completion = {
        completeopt = "menu,menuone,noinsert",
      },
      -- 文档显示配置
      view = {
        entries = {
          follow_cursor = true,
        },
      },
    })

    -- ==================== 命令行补全配置 ====================
    cmp.setup.cmdline({ "/", "?" }, {
      mapping = cmp.mapping.preset.cmdline(),
      sources = { { name = "buffer" } },
    })

    cmp.setup.cmdline(":", {
      mapping = cmp.mapping.preset.cmdline(),
      sources = cmp.config.sources({
        { name = "path" },
        { name = "cmdline" },
      }),
      matching = {
        disallow_symbol_nonprefix_matching = false,
      },
    })

    -- ==================== C/C++/CUDA/ASM 特定优化 ====================
    cmp.setup.filetype({ "c", "cpp", "cc", "cxx", "cuda", "cu", "cuh", "h", "hh", "hpp", "hxx", "asm", "assembly", "gas", "masm", "nasm", "vmasm" }, {
      sources = cmp.config.sources({
        { name = "nvim_lsp",                priority = 1000 },
        { name = "nvim_lsp_signature_help", priority = 950 },
        { name = "luasnip",                 priority = 900 },
        { name = "path",                    priority = 700 },
        { name = "buffer",                  priority = 500, keyword_length = 4 },
      }),
      matching = {
        disallow_partial_fuzzy_matching = true,
      },
    })

    -- ==================== Bash/Shell 补全优化 ====================
    cmp.setup.filetype({ "bash", "sh" }, {
      sources = cmp.config.sources({
        { name = "nvim_lsp",                priority = 1000, keyword_length = 1 },
        { name = "nvim_lsp_signature_help", priority = 900 },
        { name = "path",                    priority = 850 },
        { name = "luasnip",                 priority = 700 },
        { name = "buffer",                  priority = 500, keyword_length = 3 },
      }),
      matching = {
        disallow_partial_fuzzy_matching = false,
      },
    })

    -- ==================== Haskell/LHaskell/Cabal 补全优化 ====================
    cmp.setup.filetype({ "haskell", "lhaskell", "cabal" }, {
      sources = cmp.config.sources({
        { name = "nvim_lsp",                priority = 1100, keyword_length = 1 },
        { name = "nvim_lsp_signature_help", priority = 950 },
        { name = "luasnip",                 priority = 850 },
        { name = "buffer",                  priority = 650, keyword_length = 2 },
        { name = "path",                    priority = 600 },
      }),
      sorting = {
        priority_weight = 2,
        comparators = {
          cmp.config.compare.exact,
          cmp.config.compare.score,
          cmp.config.compare.recently_used,
          cmp.config.compare.kind,
          cmp.config.compare.sort_text,
          cmp.config.compare.length,
          cmp.config.compare.order,
        },
      },
    })

    -- ==================== Python 补全优化 ====================
    cmp.setup.filetype("python", {
      sources = cmp.config.sources({
        { name = "nvim_lsp",                priority = 1100, keyword_length = 1 },
        { name = "nvim_lsp_signature_help", priority = 980 },
        { name = "luasnip",                 priority = 900 },
        { name = "path",                    priority = 700 },
        { name = "buffer",                  priority = 650, keyword_length = 3 },
      }),
      sorting = {
        priority_weight = 2,
        comparators = {
          cmp.config.compare.exact,
          cmp.config.compare.score,
          cmp.config.compare.recently_used,
          cmp.config.compare.locality,
          cmp.config.compare.kind,
          cmp.config.compare.sort_text,
          cmp.config.compare.length,
          cmp.config.compare.order,
        },
      },
      matching = {
        disallow_partial_fuzzy_matching = false,
      },
    })

    -- ==================== Markdown 补全优化 ====================
    cmp.setup.filetype("markdown", {
      sources = cmp.config.sources({
        { name = "path",    priority = 900 },
        { name = "luasnip", priority = 750 },
        { name = "buffer",  priority = 650, keyword_length = 3 },
      }),
      matching = {
        disallow_partial_fuzzy_matching = false,
      },
    })

    -- ==================== CMake 特定补全优化 ====================
    cmp.setup.filetype("cmake", {
      sources = cmp.config.sources({
        { name = "nvim_lsp", priority = 1000, keyword_length = 1 },
        { name = "path",     priority = 800 },
        { name = "buffer",   priority = 500,  keyword_length = 2 },
      }),
    })

    local hl_groups = {
      CmpItemAbbr = { fg = "#abb2bf", bg = "none" },
      CmpItemAbbrDeprecated = { fg = "#5c6370", bg = "none", strikethrough = true },
      CmpItemAbbrMatch = { fg = "#61afef", bg = "none", bold = true },
      CmpItemAbbrMatchFuzzy = { fg = "#61afef", bg = "none", bold = true },
      CmpItemKind = { fg = "#c678dd", bg = "none" },
      CmpItemKindFunction = { fg = "#61afef", bg = "none" },
      CmpItemKindMethod = { fg = "#61afef", bg = "none" },
      CmpItemKindVariable = { fg = "#e06c75", bg = "none" },
      CmpItemKindClass = { fg = "#e5c07b", bg = "none" },
      CmpItemKindStruct = { fg = "#e5c07b", bg = "none" },
      CmpItemKindModule = { fg = "#c678dd", bg = "none" },
      CmpItemKindConstant = { fg = "#d19a66", bg = "none" },
      CmpItemKindKeyword = { fg = "#c678dd", bg = "none" },
      CmpItemKindSnippet = { fg = "#98c379", bg = "none" },
      CmpItemKindText = { fg = "#abb2bf", bg = "none" },
      CmpItemMenu = { fg = "#6b7a8f", bg = "none", italic = true },
      CmpGhostText = { fg = "#5c6370", bg = "none", italic = true },
    }

    for group, opts in pairs(hl_groups) do
      vim.api.nvim_set_hl(0, group, opts)
    end
  end,
}
