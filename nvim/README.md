# ppQwQqq's Neovim Config

> 一个现代化、可维护、偏工程化的 Neovim 配置，聚焦 C/C++/CUDA，同时兼顾 Lua/Python/Markdown 日常开发。

## ✨ 当前配置亮点

- 🚀 使用 **lazy.nvim** 管理插件，按需加载，启动更快
- 🎨 默认主题为 **TokyoNight**（透明风格 + 细节高亮优化）
- ◼️ 内置黑白终端主题（黑底白字 + 灰阶 ANSI 调色板）
- 🧠 完整 **LSP** 体验（C/C++/CUDA 使用 Clice，另含 lua_ls / pyright 等）
- 🔍 **Telescope** 搜索 + **nvim-rip-substitute** 轻量替换
- 🌳 `nvim .` 自动打开 **NvimTree**
- 📦 **Bufferline** 视觉与交互已优化（保留原有快捷键体系）
- 🧵 缩进线采用分工方案：
  - `ibl` 负责基础缩进线
  - `mini.indentscope` 负责 scope 指示
- 📝 拼写检查采用 Neovim 内置 `spell` + Treesitter 语义捕获
- 🐛 **DAP** 调试链路（nvim-dap + dap-ui + virtual-text）
- 📐 **no-neck-pain** 居中布局（`<leader>un`，单窗口自动两侧垫宽、分屏自适应收起）
- 📏 **Comment Bar Guides**（`<leader>uB`，LLVM 风格注释 bar 的纵向对齐指示器）
- 📚 **Doxygen 关键字高亮**（`brief`/`param`/`return` 等文档命令自动 bg 高亮）

---

## 📋 环境要求

- **Neovim >= 0.11.0**（当前已在 0.12.4 验证）
- Git
- ripgrep (`rg`)
- fzf
- lazygit（可选）
- xclip 或 wl-clipboard（系统剪贴板）
- Node.js（部分插件依赖）

---

## 🚀 快速开始

### 1) 克隆配置

```bash
git clone https://github.com/2876225417/nvim ~/.config/nvim
cd ~/.config/nvim
```

### 2) 一键初始化（推荐）

```bash
./scripts/bootstrap.sh
```

该脚本会自动安装系统依赖、同步全部 lazy.nvim 插件，并安装
LSP、格式化器和调试器等 Mason 工具。脚本可重复执行，已经安装的内容会被跳过或更新。

已有系统开发环境时，可以跳过系统包安装：

```bash
./scripts/bootstrap.sh --skip-system
```

如只需同步插件、不安装 Mason 工具：

```bash
./scripts/bootstrap.sh --skip-system --skip-mason
```

### 3) 启动

```bash
nvim
```

即使未执行初始化脚本，首次启动仍会自动安装 lazy.nvim；但建议运行脚本，以一次性补齐外部依赖。

C/C++/CUDA 使用 [Clice](https://github.com/clice-io/clice/tree/main/editors/nvim)，由 Mason 安装。
CMake 项目可用 `cmake -B build -DCMAKE_EXPORT_COMPILE_COMMANDS=ON` 生成编译数据库，
让 Clice 读取项目的编译参数。

### 4) 健康检查（建议）

```vim
:checkhealth
```

---

## 📁 目录结构

```text
~/.config/nvim/
├── init.lua
├── lazy-lock.json
├── lua/
│   ├── core/
│   │   ├── options.lua
│   │   ├── keymaps.lua
│   │   ├── keymap_stats.lua
│   │   ├── spell.lua
│   │   ├── comment_bar.lua
│   │   └── doxygen_hl.lua
│   └── plugins/
│       ├── setup.lua
│       ├── lsp.lua
│       ├── ui.lua
│       ├── visuals.lua
│       ├── search.lua
│       └── ...
└── README.md
```

---

## ⌨️ 常用快捷键（节选）

### 搜索与替换

| 快捷键 | 功能 |
|---|---|
| `<leader>ff` | Telescope 搜索文件 |
| `<leader>fg` | Telescope 全局文本搜索 |
| `<leader>fb` | Telescope 缓冲区 |
| `<leader>fr` | 最近文件 |
| `<leader>sr` | RipSubstitute（项目/通用替换入口） |
| `<leader>sf` | RipSubstitute（文件内替换入口） |
| `<leader>sw` | RipSubstitute（当前词/可视选择替换） |

### 文件树 / Buffer / 终端

| 快捷键 | 功能 |
|---|---|
| `<leader>e` | 切换 NvimTree |
| `<leader>bn` / `<leader>bN` | 下一个 / 上一个 buffer |
| `<leader>bd` | 关闭当前 buffer |
| `<C-\>` | 切换终端 |
| `<leader>tg` | 打开 Lazygit；未安装时回退到 Telescope Git 状态 |

### Git

| 快捷键 | 功能 |
|---|---|
| `<leader>gS` | 查看仓库改动状态 |
| `<leader>gC` | 查看仓库提交历史 |
| `<leader>gB` | 查看当前文件提交历史 |
| `]c` / `[c` | 下一个 / 上一个 Git hunk |
| `<leader>hp` | 预览当前 hunk |
| `<leader>hs` / `<leader>hu` | 暂存 / 暂存或取消暂存 hunk |
| `<leader>hd` | 当前文件 Git diff |

### LSP 与诊断

| 快捷键 | 功能 |
|---|---|
| `gd` / `gr` | 跳转定义 / 引用 |
| `K` | 悬停文档 |
| `<leader>rn` | 重命名 |
| `<leader>ca` | Code Action |
| `]d` / `[d` | 下一个 / 上一个诊断 |
| `<leader>xx` | Trouble 诊断面板 |

### Zen 模式

| 快捷键 | 功能 |
|---|---|
| `<leader>uz` | 切换 Zen Mode（85% 宽度） |
| `<leader>uzt` | Zen Mode（50 列，终端宽度） |
| `<leader>uzf` | Zen Mode（80 列） |

### 布局 / 辅助显示

| 快捷键 | 功能 |
|---|---|
| `<leader>un` | 切换居中布局（no-neck-pain：单窗口两侧垫宽，分屏自动收起/恢复） |
| `<leader>uB` | 切换 LLVM 注释 bar 纵向对齐指示器（开启后光标经过 bar 行时更新 rail，离开后保持显示，再按关闭） |
| `<leader>um` / `<leader>uM` / `<leader>uc` | 小地图 切换 / 打开 / 关闭 |
| `<leader><leader>` | which-key 一次摊平显示**全部** leader 快捷键（group 全展开，按后缀直接选，无需逐层试 leading key） |

---

## 🔌 当前插件清单（完整）

> 说明：以下为当前配置中声明的全部插件仓库（去重后）。

### 插件管理

- `folke/lazy.nvim`

### 基础 UI / 主题 / 视觉

- `folke/tokyonight.nvim`
- `fenetikm/falcon`
- `NLKNguyen/papercolor-theme`
- `morhetz/gruvbox`
- `sainnhe/gruvbox-material`
- `nvim-lualine/lualine.nvim`
- `akinsho/bufferline.nvim`
- `nvim-tree/nvim-tree.lua`
- `nvim-tree/nvim-web-devicons`
- `folke/which-key.nvim`
- `NvChad/nvim-colorizer.lua`
- `RRethy/vim-illuminate`
- `stevearc/dressing.nvim`
- `folke/noice.nvim`
- `MunifTanjim/nui.nvim`
- `rcarriga/nvim-notify`
- `petertriho/nvim-scrollbar`
- `kevinhwang91/nvim-hlslens`
- `gorbit99/codewindow.nvim`
- `levouh/tint.nvim`
- `echasnovski/mini.nvim`
- `goolord/alpha-nvim`
- `lukas-reineke/indent-blankline.nvim`
- `SmiteshP/nvim-navic`

### 编辑增强 / 工作流

- `windwp/nvim-autopairs`
- `numToStr/Comment.nvim`
- `nmac427/guess-indent.nvim`
- `okuuva/auto-save.nvim`
- `folke/persistence.nvim`
- `folke/zen-mode.nvim`
- `shortcuts/no-neck-pain.nvim`
- `matze/vim-move`
- `tpope/vim-sleuth`
- `RaafatTurki/hex.nvim`
- `atiladefreitas/dooing`
- `folke/snacks.nvim`

### 搜索 / 跳转 / 诊断

- `nvim-telescope/telescope.nvim`
- `nvim-lua/plenary.nvim`
- `nvim-telescope/telescope-fzf-native.nvim`
- `nvim-telescope/telescope-ui-select.nvim`
- `chrisgrieser/nvim-rip-substitute`
- `folke/trouble.nvim`
- `folke/todo-comments.nvim`
- `simrat39/symbols-outline.nvim`

### LSP / 补全 / 代码智能

- `neovim/nvim-lspconfig`
- `williamboman/mason.nvim`
- `williamboman/mason-lspconfig.nvim`
- `j-hui/fidget.nvim`
- `folke/neodev.nvim`
- `ray-x/lsp_signature.nvim`
- `hrsh7th/nvim-cmp`
- `hrsh7th/cmp-nvim-lsp`
- `hrsh7th/cmp-buffer`
- `hrsh7th/cmp-path`
- `hrsh7th/cmp-cmdline`
- `hrsh7th/cmp-nvim-lsp-signature-help`
- `L3MON4D3/LuaSnip`
- `saadparwaiz1/cmp_luasnip`
- `rafamadriz/friendly-snippets`
- `onsails/lspkind.nvim`
- `danymat/neogen`

### Treesitter / Markdown / 文本语义

- `nvim-treesitter/nvim-treesitter`
- `nvim-treesitter/nvim-treesitter-textobjects`
- `nvim-treesitter/nvim-treesitter-context`
- `nvim-treesitter/playground`
- `windwp/nvim-ts-autotag`
- `HiPhish/rainbow-delimiters.nvim`
- `MeanderingProgrammer/render-markdown.nvim`
- `dhruvasagar/vim-table-mode`
- `mzlogin/vim-markdown-toc`
- `preservim/vim-markdown`

### Git 与版本控制

- `lewis6991/gitsigns.nvim`

### 调试（DAP）

- `mfussenegger/nvim-dap`
- `rcarriga/nvim-dap-ui`
- `nvim-neotest/nvim-nio`
- `theHamsta/nvim-dap-virtual-text`
- `jay-babu/mason-nvim-dap.nvim`

### 终端

- `akinsho/toggleterm.nvim`

---

## 🧠 说明与约定

- 默认主题：`tokyonight-night`（透明背景）
- 注释色加亮为 `#7c87b8`（默认 `#565f89` 在 night 背景下过暗），见 `lua/plugins/visuals.lua` 的 `on_highlights`
- Comment Bar Guides：`lua/core/comment_bar.lua`，识别 LLVM 风格 bar（`//===- ... -===//`，含文件头文本与纯分隔行），用窗口本地 `colorcolumn` 画 rail
- Doxygen 关键字高亮：`lua/core/doxygen_hl.lua`，对 `///`/`//!`/`/** */` 文档注释中的 doxygen 命令（`\brief`、`@param`、`\return`、`\note` 等约 30 个）按角色分组加 bg 高亮：结构类（brief/file/author/section…）紫、参数类（param/tparam）蓝、返回类（return/retval/throw/exception）绿、警示类（note/warning/todo/deprecated…）琥珀、引用类（see/sa/ref/example）青、代码块类（code/verbatim）灰蓝；纯 Lua 正则 + extmark 实现，仅限 c/cpp/cuda/glsl/hlsl，输入防抖 200ms，可通过 `require("core.doxygen_hl").setup({ ... })` 覆盖 `filetypes`/`max_lines`/`debounce_ms`
- ToggleTerm 与普通 `:terminal` 使用独立黑白主题，不影响编辑区配色
- 搜索替换：统一使用 `nvim-rip-substitute`（不使用大面板方案）
- 缩进渲染：`ibl`（基础线）+ `mini.indentscope`（scope）
- Zen Mode 快捷键统一在 `lua/core/keymaps.lua`

---

## 🔧 常见维护命令

```bash
# 更新插件
nvim --headless "+Lazy! sync" +qa

# 校验配置能否正常加载
nvim --headless "+qa"
```

---

## 📄 License

MIT
