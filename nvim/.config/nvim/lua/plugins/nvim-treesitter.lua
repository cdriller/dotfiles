return {
    src = "https://github.com/nvim-treesitter/nvim-treesitter",
    setup = function()
        local install = require("nvim-treesitter.install")
        install.install({ "python", "lua", "c", "bash", "markdown" })
    end
}
