local M = {}

local languages = {
  "lua", "luadoc", "printf", "vim", "vimdoc", "python", "c", "cpp",
  "jai", "regex", "comment", "markdown", "markdown_inline", "html",
}

local function attach(buf)
  local ft = vim.bo[buf].filetype
  local lang = vim.treesitter.language.get_lang(ft) or ft
  if not vim.tbl_contains(languages, lang) or not vim.treesitter.language.add(lang) then
    return
  end
  if vim.treesitter.query.get(lang, "highlights") then
    vim.treesitter.start(buf, lang)
  end
  if vim.treesitter.query.get(lang, "indents") then
    vim.bo[buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
  end
end

local function configure_compiler()
  if vim.fn.has("win32") ~= 1 or vim.env.CC then return end
  local clang = vim.fn.exepath("clang")
  if clang == "" then return end
  local target = vim.trim(vim.fn.system({ clang, "-dumpmachine" }))
  if vim.v.shell_error ~= 0 then return end
  vim.env.CC = clang
  if target:match("^[%w_]+%-w64%-windows%-gnu$") then
    -- The CLI defaults to MSVC on Windows; use the MinGW Clang target to find its C runtime.
    vim.env.CFLAGS = vim.trim("--target=" .. target .. " " .. (vim.env.CFLAGS or ""))
  end
end

function M.config(_, opts)
  opts = opts or {}
  local ts = require("nvim-treesitter")
  ts.setup({ install_dir = opts.install_dir or vim.fn.stdpath("data") .. "/treesitter-main" })

  local group = vim.api.nvim_create_augroup("DotfilesTreesitter", { clear = true })
  vim.api.nvim_create_autocmd("User", {
    group = group,
    pattern = "TSUpdate",
    callback = function()
      require("nvim-treesitter.parsers").jai = {
        install_info = {
          url = "https://github.com/constantitus/tree-sitter-jai",
          revision = "c61176d276761e6ee44a86b018446a1608b47b99",
        },
      }
    end,
  })
  vim.api.nvim_create_autocmd("FileType", {
    group = group,
    callback = function(event) attach(event.buf) end,
  })

  local can_install = vim.fn.executable("tree-sitter") == 1
  if can_install then configure_compiler() end
  if opts.auto_install ~= false and can_install then
    ts.install(languages):await(function(err, installed)
      if err then
        vim.schedule(function() vim.notify(tostring(err), vim.log.levels.ERROR) end)
      elseif installed then
        vim.schedule(function()
          for _, buf in ipairs(vim.api.nvim_list_bufs()) do
            if vim.api.nvim_buf_is_loaded(buf) then attach(buf) end
          end
        end)
      end
    end)
  end
end

return M
