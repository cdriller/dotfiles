return {
    src = "https://github.com/nvim-lualine/lualine.nvim",
    setup = function ()
        local function is_diff_mode()
            return vim.wo.diff and "DIFF" or ""
        end

        local function window_cwd()
            return vim.fn.getcwd(0)
        end

        local function session_cwd()
            return vim.fn.getcwd(-1, -1)
        end

        local function has_local_cwd()
            return window_cwd() ~= session_cwd()
        end

        local function cwd_component()
            return " " .. vim.fn.fnamemodify(window_cwd(), ":~")
        end

        local function tab_cwd_label(_, tab)
            return string.format("%d: %s", tab.tabnr, vim.fn.fnamemodify(vim.fn.getcwd(-1, tab.tabnr), ":~"))
        end

        local opts = {
            options = {
                icons_enabled = true,
                component_separators = { left = "", right = "" },
                section_separators = { left = "", right = "" },
                disabled_filetypes = {
                    statusline = {},
                    winbar = {},
                },
                ignore_focus = {},
                always_divide_middle = false,
                always_show_tabline = true,
                globalstatus = true,
                refresh = {
                    statusline = 1000,
                    tabline = 1000,
                    winbar = 1000,
                    refresh_time = 16,         -- ~60fps
                    events = {
                        "WinEnter",
                        "BufEnter",
                        "BufWritePost",
                        "SessionLoadPost",
                        "FileChangedShellPost",
                        "VimResized",
                        "Filetype",
                        "CursorMoved",
                        "CursorMovedI",
                        "ModeChanged",
                    },
                },
            },
            sections = {
                lualine_a = {},
                lualine_b = { "branch", is_diff_mode, { "filename", newfile_status = true } },
                lualine_c = { "filetype", "fileformat", "encoding", "filesize", "%=", "diff", "diagnostics", "lsp_status" },
                lualine_x = { "location", "%L" },
                lualine_y = {},
                lualine_z = {},
            },
            inactive_sections = {
                lualine_a = {},
                lualine_b = {},
                lualine_c = { "filename" },
                lualine_x = {},
                lualine_y = {},
                lualine_z = {},
            },
            tabline = {
                lualine_a = {
                    {
                        "tabs",
                        mode = 1,
                        max_length = function() return vim.o.columns end,
                        fmt = tab_cwd_label,
                    },
                },
            },
            winbar = {
                lualine_c = {
                    { cwd_component, cond = has_local_cwd },
                    { "filename" },
                },
            },
            inactive_winbar = {
                lualine_c = {
                    { cwd_component, cond = has_local_cwd },
                    { "filename" },
                },
            },
            extensions = { "fzf", "mundo", "fugitive", "man" },
        }

        require("lualine").setup(opts)
    end,
}
