-- debug.lua
--
-- Shows how to use the DAP plugin to debug your code.
--
-- Upstream kickstart configures this for Go; this fork configures it for Rust
-- (via `codelldb`), but it can be extended to other languages as well.
-- That's why it's called kickstart.nvim and not kitchen-sink.nvim ;)
--
-- To debug Rust: set a breakpoint with <leader>b, then press <F5> in a Rust buffer
-- and pick one of the `Cargo: ...` configurations (see the bottom of this file).

vim.pack.add {
  'https://github.com/mfussenegger/nvim-dap',
  'https://github.com/rcarriga/nvim-dap-ui',
  'https://github.com/nvim-neotest/nvim-nio',
  'https://github.com/mason-org/mason.nvim',
  'https://github.com/jay-babu/mason-nvim-dap.nvim',
}

-- Basic debugging keymaps, feel free to change to your liking!
vim.keymap.set('n', '<F5>', function() require('dap').continue() end, { desc = 'Debug: Start/Continue' })
vim.keymap.set('n', '<F1>', function() require('dap').step_into() end, { desc = 'Debug: Step Into' })
vim.keymap.set('n', '<F2>', function() require('dap').step_over() end, { desc = 'Debug: Step Over' })
vim.keymap.set('n', '<F3>', function() require('dap').step_out() end, { desc = 'Debug: Step Out' })
vim.keymap.set('n', '<leader>b', function() require('dap').toggle_breakpoint() end, { desc = 'Debug: Toggle Breakpoint' })
vim.keymap.set('n', '<leader>B', function() require('dap').set_breakpoint(vim.fn.input 'Breakpoint condition: ') end, { desc = 'Debug: Set Breakpoint' })
-- Toggle to see last session result. Without this, you can't see session output in case of unhandled exception.
vim.keymap.set('n', '<F7>', function() require('dapui').toggle() end, { desc = 'Debug: See last session result.' })
-- Stops the program and ends the session; the dap-ui panels close with it (see the listeners below)
vim.keymap.set('n', '<leader>dq', function() require('dap').terminate() end, { desc = '[D]ebug: [Q]uit (stop the debugger)' })

local dap = require 'dap'
local dapui = require 'dapui'

require('mason-nvim-dap').setup {
  -- Makes a best effort to setup the various debuggers with
  -- reasonable debug configurations
  automatic_installation = true,

  -- You can provide additional configuration to the handlers,
  -- see mason-nvim-dap README for more information
  handlers = {
    -- mason-nvim-dap would also give Rust generic "Path to executable" launch
    -- configurations. Rust gets the cargo-aware ones defined below instead.
    codelldb = function(config)
      config.filetypes = vim.tbl_filter(function(ft) return ft ~= 'rust' end, config.filetypes)
      require('mason-nvim-dap').default_setup(config)
    end,
  },

  -- You'll need to check that you have the required things installed
  -- online, please don't ask me how to install them :)
  ensure_installed = {
    -- Update this to ensure that you have the debuggers for the langs you want
    'codelldb',
  },
}

-- Dap UI setup
-- For more information, see |:help nvim-dap-ui|
---@diagnostic disable-next-line: missing-fields
dapui.setup {
  -- Set icons to characters that are more likely to work in every terminal.
  --    Feel free to remove or use ones that you like more! :)
  --    Don't feel like these are good choices.
  icons = { expanded = '▾', collapsed = '▸', current_frame = '*' },
  ---@diagnostic disable-next-line: missing-fields
  controls = {
    icons = {
      pause = '⏸',
      play = '▶',
      step_into = '⏎',
      step_over = '⏭',
      step_out = '⏮',
      step_back = 'b',
      run_last = '▶▶',
      terminate = '⏹',
      disconnect = '⏏',
    },
  },
  -- The default sidebar is 40 columns, too narrow for Rust types and values.
  -- Sizes below 1 are a fraction of the screen (width for the sidebar, height for the
  -- bottom tray); element sizes split the sidebar's height between its panes.
  layouts = {
    {
      elements = {
        { id = 'scopes', size = 0.5 }, -- local variables get half the height
        { id = 'watches', size = 0.2 },
        { id = 'stacks', size = 0.2 },
        { id = 'breakpoints', size = 0.1 },
      },
      size = 0.35,
      position = 'left',
    },
    {
      elements = { 'repl', 'console' },
      size = 10,
      position = 'bottom',
    },
  },
}

-- Change breakpoint icons
vim.api.nvim_set_hl(0, 'DapBreak', { fg = '#e51400' })
vim.api.nvim_set_hl(0, 'DapStop', { fg = '#ffcc00' })
local breakpoint_icons = vim.g.have_nerd_font
    and { Breakpoint = '', BreakpointCondition = '', BreakpointRejected = '', LogPoint = '', Stopped = '' }
  or { Breakpoint = '●', BreakpointCondition = '⊜', BreakpointRejected = '⊘', LogPoint = '◆', Stopped = '⭔' }
for type, icon in pairs(breakpoint_icons) do
  local tp = 'Dap' .. type
  local hl = (type == 'Stopped') and 'DapStop' or 'DapBreak'
  vim.fn.sign_define(tp, { text = icon, texthl = hl, numhl = hl })
end

dap.listeners.after.event_initialized['dapui_config'] = dapui.open
dap.listeners.before.event_terminated['dapui_config'] = dapui.close
dap.listeners.before.event_exited['dapui_config'] = dapui.close
-- Stopping a session early (<leader>dq, `:DapTerminate`, the ⏹ button) sends `disconnect`
-- to adapters like codelldb that lack a `terminate` request, and then neither event above arrives
dap.listeners.before.disconnect['dapui_config'] = function() dapui.close() end

-- [[ Rust ]]
--  Press <F5> in a Rust buffer to pick one of these. Each one builds the project with
--  cargo first (in the background, so the editor stays usable), then launches the result
--  under `codelldb`. If the build yields several executables (multiple `[[bin]]`s, a
--  workspace, or lib + integration-test targets) you're asked which one to debug.
--  A failed build shows cargo's errors and aborts the run.
--
--  Like the cargo runner in init.lua, cargo runs from the project root (the nearest
--  `Cargo.lock`, else `Cargo.toml`). Binaries run there too, as with `cargo run`; test
--  binaries run from their own package's directory, as with `cargo test`.
--
--  See `:help dap-configuration` for how these tables work.

---@class CargoExecutable
---@field name string Target name, e.g. the crate or test file name
---@field kind string Target kind: `bin`, `lib`, `test`, `example`, ...
---@field path string Path to the built executable
---@field dir string Directory of the package's `Cargo.toml`

--- Runs `cargo <args>` in the background and returns the executables it built, or nil if
--- the build failed. Must run inside a coroutine, which nvim-dap provides when it resolves
--- a configuration.
---@param args string[] e.g. `{ 'build' }` or `{ 'test', '--no-run' }`
---@param root string
---@return CargoExecutable[]?
local function cargo_executables(args, root)
  local co = coroutine.running()
  vim.notify('Debug: cargo ' .. table.concat(args, ' '))
  -- JSON messages on stdout tell us what was built; errors are still rendered on stderr
  local cmd = vim.list_extend({ 'cargo' }, args)
  table.insert(cmd, '--message-format=json-render-diagnostics')
  vim.system(cmd, { cwd = root, text = true }, function(result)
    vim.schedule(function() coroutine.resume(co, result) end)
  end)
  local result = coroutine.yield() ---@type vim.SystemCompleted
  if result.code ~= 0 then
    vim.notify('Debug: cargo build failed\n' .. result.stderr, vim.log.levels.ERROR)
    return nil
  end

  local executables = {}
  for line in vim.gsplit(result.stdout, '\n', { trimempty = true }) do
    local ok, msg = pcall(vim.json.decode, line)
    -- `executable` is JSON null (vim.NIL) for libraries. `cargo test` also builds the
    -- plain binaries (integration tests can run them), so keep only test harnesses there.
    local wanted = ok
      and msg.reason == 'compiler-artifact'
      and type(msg.executable) == 'string'
      and msg.target.kind[1] ~= 'custom-build'
      and msg.profile.test == (args[1] == 'test')
    if wanted then
      table.insert(executables, { name = msg.target.name, kind = msg.target.kind[1], path = msg.executable, dir = vim.fs.dirname(msg.manifest_path) })
    end
  end
  return executables
end

--- Asks which executable to debug when there is more than one. Must run inside a coroutine.
---@param executables CargoExecutable[]
---@return CargoExecutable?
local function pick_executable(executables)
  if #executables <= 1 then return executables[1] end
  local co = coroutine.running()
  vim.ui.select(executables, {
    prompt = 'Debug which executable?',
    format_item = function(exe) return ('%s (%s)'):format(exe.name, exe.kind) end,
  }, function(choice)
    vim.schedule(function() coroutine.resume(co, choice) end)
  end)
  return coroutine.yield()
end

--- Splits a command line into arguments, honouring "double" and 'single' quotes.
---@param str string
---@return string[]
local function split_args(str)
  local args, current, quote = {}, nil, nil ---@type string[], string?, string?
  for ch in str:gmatch '.' do
    if quote then
      if ch == quote then
        quote = nil
      else
        current = current .. ch
      end
    elseif ch == '"' or ch == "'" then
      quote, current = ch, current or ''
    elseif ch:match '%s' then
      if current then table.insert(args, current) end
      current = nil
    else
      current = (current or '') .. ch
    end
  end
  if current then table.insert(args, current) end
  return args
end

--- A configuration that is built on demand: nvim-dap calls the metatable's `__call` (inside
--- a coroutine) each time it is started, and debugs the configuration that returns.
---@param name string Shown in the <F5> picker
---@param opts { cargo: string[], args_prompt: string?, test: boolean? }
local function cargo_config(name, opts)
  return setmetatable({ name = name, type = 'codelldb', request = 'launch' }, {
    __call = function(config)
      local root = vim.fs.root(0, { 'Cargo.lock', 'Cargo.toml' }) or vim.fn.getcwd()
      -- Ask before building, so you aren't interrupted after waiting for cargo
      local args = opts.args_prompt and split_args(vim.fn.input(opts.args_prompt)) or {}

      local exe
      local executables = cargo_executables(opts.cargo, root)
      if executables and #executables == 0 then
        vim.notify('Debug: cargo built no executables', vim.log.levels.WARN)
      elseif executables then
        exe = pick_executable(executables)
      end

      return {
        name = config.name,
        type = config.type,
        request = config.request,
        program = exe and exe.path or dap.ABORT, -- nvim-dap cancels the run on ABORT
        args = args,
        cwd = exe and (opts.test and exe.dir or root),
        -- Loads the Rust toolchain's pretty-printers (String, Vec, Option, ...) and
        -- keeps stepping out of the standard library
        sourceLanguages = { 'rust' },
      }
    end,
  })
end

dap.configurations.rust = {
  cargo_config('Cargo: debug binary', { cargo = { 'build' } }),
  cargo_config('Cargo: debug binary (with args)', { cargo = { 'build' }, args_prompt = 'Program arguments: ' }),
  -- Test binaries take a name filter as their first argument, like `cargo test <filter>`
  cargo_config('Cargo: debug tests', { cargo = { 'test', '--no-run' }, args_prompt = 'Test filter (empty for all): ', test = true }),
}
