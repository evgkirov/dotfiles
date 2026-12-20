local function switch_window(nvim_direction, direction)
    return function()
        local fallback = "aerospace focus " .. direction .. " --boundaries-action fail"
        if direction == "left" or direction == "right" then
            fallback = fallback .. " || aerospace focus-monitor " .. direction
        end
        fallback = "(" .. fallback .. ") > /dev/null 2>&1"
        if vim.env.TMUX then
            fallback = "sh ~/.config/aerospace/navigate.sh " .. direction .. " > /dev/null 2>&1"
        end
        local oldnr = vim.fn.winnr()
        if vim.api.nvim_win_get_config(0).zindex then
            -- Ignore floating windows
            os.execute(fallback)
            return
        end
        vim.cmd.wincmd(nvim_direction)
        if oldnr == vim.fn.winnr() then
            os.execute(fallback)
        end
    end
end

vim.keymap.set({ "n", "t", "v", "i" }, "<C-h>", switch_window("h", "left"), { desc = "Focus 󰁍" })
vim.keymap.set({ "n", "t", "v", "i" }, "<C-j>", switch_window("j", "down"), { desc = "Focus 󰁅" })
vim.keymap.set({ "n", "t", "v", "i" }, "<C-k>", switch_window("k", "up"), { desc = "Focus 󰁝" })
vim.keymap.set({ "n", "t", "v", "i" }, "<C-l>", switch_window("l", "right"), { desc = "Focus 󰁔" })
