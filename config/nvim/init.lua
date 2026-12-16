-- Minimal Neovim config (no plugins; light for low-power CPU)
vim.g.mapleader = " "
local o = vim.opt
o.number = true; o.relativenumber = true; o.termguicolors = true
o.expandtab = true; o.shiftwidth = 2; o.tabstop = 2; o.smartindent = true
o.ignorecase = true; o.smartcase = true; o.clipboard = "unnamedplus"
o.undofile = true; o.signcolumn = "yes"; o.scrolloff = 8; o.mouse = "a"
vim.cmd.colorscheme("habamax")
vim.keymap.set("n", "<leader>e", ":Explore<CR>")
vim.keymap.set("n", "<leader>w", ":w<CR>")
vim.keymap.set("n", "<Esc>", ":nohlsearch<CR>")
