--- The theme the `omp` instances this config starts paint with: nvim's own, so
--- the agent's pane and the buffer beside it read as one surface.
---
--- The colours are omp's catppuccin ones -- the palette catppuccin-nvim gives
--- the editor (mocha on a dark terminal, latte on a light one), keyword mauve,
--- function blue, string green, number peach, type yellow, operator sky --
--- while the backgrounds are none: omp's catppuccin themes fill a user turn,
--- a tool box and the status line with mantle, surface0 and crust, and this
--- editor runs transparent (nvim-transparent, lua/terminal_plugins), so those
--- filled rectangles are the one thing in the pane that is not the page. Omp
--- takes `""` for "the terminal's own background", so every band but the
--- selection is left to the terminal, and the pane reads as another buffer of
--- the same window.
---
--- The overlay rides on the process (`--config`), never in omp's own settings
--- directory: an `omp` started by hand keeps the theme the user picked there,
--- while every instance this config opens follows the editor. The colour
--- itself is a theme file, because omp resolves `theme.dark` by name and a
--- name is either built in or a JSON file under the agent's `themes`
--- directory -- there is no flag that carries colours inline. The two files
--- this module writes there are named `nvim-*`, so they sit in the picker
--- beside the built-in themes as what they are.
---
--- The same overlay carries how a resize of the pane is painted
--- (`tui.resizeScrollback: preserve`): omp's default erases the scrollback and
--- replays the whole conversation at the new width, which in the nvim terminal
--- means thousands of duplicate lines in the buffer's history and the view
--- jumping with them, while `preserve` repaints the viewport only.

local M = {}

--- Catppuccin mocha, the flavor `catppuccin-mocha` paints.
local MOCHA = {
  rosewater = '#f5e0dc',
  flamingo = '#f2cdcd',
  pink = '#f5c2e7',
  mauve = '#cba6f7',
  red = '#f38ba8',
  maroon = '#eba0ac',
  peach = '#fab387',
  yellow = '#f9e2af',
  green = '#a6e3a1',
  teal = '#94e2d5',
  sky = '#89dceb',
  sapphire = '#74c7ec',
  blue = '#89b4fa',
  lavender = '#b4befe',
  text = '#cdd6f4',
  subtext1 = '#bac2de',
  subtext0 = '#a6adc8',
  overlay2 = '#9399b2',
  overlay1 = '#7f849c',
  overlay0 = '#6c7086',
  surface2 = '#585b70',
  surface1 = '#45475a',
  surface0 = '#313244',
  base = '#1e1e2e',
  mantle = '#181825',
  crust = '#11111b',
}

--- Catppuccin latte, the one a light terminal gets.
local LATTE = {
  rosewater = '#dc8a78',
  flamingo = '#dd7878',
  pink = '#ea76cb',
  mauve = '#8839ef',
  red = '#d20f39',
  maroon = '#e64553',
  peach = '#fe640b',
  yellow = '#df8e1d',
  green = '#40a02b',
  teal = '#179299',
  sky = '#04a5e5',
  sapphire = '#209fb5',
  blue = '#1e66f5',
  lavender = '#7287fd',
  text = '#4c4f69',
  subtext1 = '#5c5f77',
  subtext0 = '#6c6f85',
  overlay2 = '#7c7f93',
  overlay1 = '#8c8fa1',
  overlay0 = '#9ca0b0',
  surface2 = '#acb0be',
  surface1 = '#bcc0cc',
  surface0 = '#ccd0da',
  base = '#eff1f5',
  mantle = '#e6e9ef',
  crust = '#dce0e8',
}

--- Every color omp has, named for the palette color it takes on a dark
--- terminal. `false` is a background left empty: the terminal's own.
local ROLES = {
  accent = 'peach',
  bashMode = 'teal',
  btwMode = 'peach',
  border = 'blue',
  borderAccent = 'lavender',
  borderMuted = 'surface0',
  customMessageBg = false,
  customMessageLabel = 'mauve',
  customMessageText = '',
  dim = 'overlay0',
  error = 'red',
  link = 'blue',
  mdCode = 'rosewater',
  mdCodeBlock = 'text',
  mdCodeBlockBorder = 'surface0',
  mdHeading = 'peach',
  mdHr = 'surface0',
  mdLink = 'blue',
  mdLinkUrl = 'overlay0',
  mdListBullet = 'peach',
  mdQuote = 'overlay1',
  mdQuoteBorder = 'surface0',
  muted = 'overlay1',
  pythonMode = 'yellow',
  selectedBg = 'surface0',
  statusLineBg = 'crust',
  statusLineContext = 'mauve',
  statusLineCost = 'maroon',
  statusLineDirty = 'peach',
  statusLineGitClean = 'green',
  statusLineGitDirty = 'yellow',
  statusLineModel = 'pink',
  statusLineOutput = 'maroon',
  statusLinePath = 'teal',
  statusLineSep = 'surface1',
  statusLineSpend = 'sapphire',
  statusLineStaged = 'green',
  statusLineSubagents = 'peach',
  statusLineUntracked = 'sky',
  success = 'green',
  syntaxComment = 'overlay0',
  syntaxFunction = 'blue',
  syntaxKeyword = 'mauve',
  syntaxNumber = 'peach',
  syntaxOperator = 'sky',
  syntaxPunctuation = 'overlay2',
  syntaxString = 'green',
  syntaxType = 'yellow',
  syntaxVariable = 'text',
  text = '',
  thinkingHigh = 'mauve',
  thinkingLow = 'blue',
  thinkingMedium = 'sapphire',
  thinkingMinimal = 'overlay0',
  thinkingOff = 'surface0',
  thinkingText = 'overlay1',
  thinkingXhigh = 'pink',
  toolDiffAdded = 'green',
  toolDiffContext = 'overlay1',
  toolDiffRemoved = 'red',
  toolErrorBg = false,
  toolOutput = 'overlay1',
  toolPendingBg = false,
  toolSuccessBg = false,
  toolText = '',
  toolTitle = 'lavender',
  userMessageBg = false,
  userMessageText = '',
  warning = 'yellow',
}

--- Where the dark map above needs another palette color on a light page: the
--- roles whose mocha value loses its contrast against latte's paper.
local LIGHT = {
  accent = 'mauve',
  bashMode = 'green',
  btwMode = 'mauve',
  border = 'lavender',
  borderAccent = 'sapphire',
  borderMuted = 'surface1',
  dim = 'overlay1',
  mdCode = 'teal',
  mdCodeBlock = 'green',
  mdCodeBlockBorder = 'surface2',
  mdHr = 'surface2',
  mdLinkUrl = 'overlay1',
  mdListBullet = 'sapphire',
  mdQuote = 'subtext0',
  mdQuoteBorder = 'surface2',
  muted = 'subtext0',
  statusLineContext = 'lavender',
  statusLineOutput = 'mauve',
  statusLineSubagents = 'mauve',
  syntaxComment = 'overlay1',
  thinkingOff = 'surface1',
  thinkingText = 'overlay0',
  toolOutput = 'subtext0',
  toolTitle = 'blue',
}

--- The two themes this module writes, each a name omp resolves and the palette
--- its roles are read from.
local VARIANTS = {
  { name = 'nvim-mocha', palette = MOCHA, overrides = {} },
  { name = 'nvim-latte', palette = LATTE, overrides = LIGHT },
}

--- omp's agent directory, where it looks a theme name up.
---@return string
local function themes_dir()
  return vim.fs.joinpath(vim.env.HOME, '.omp', 'agent', 'themes')
end

--- Where the overlay is written: nvim's cache, since it describes the editor's
--- instances rather than omp's own settings.
---@return string
local function overlay_path()
  return vim.fs.joinpath(vim.fn.stdpath 'cache', 'omp-theme.yml')
end

--- Write one theme file: every role resolved against `variant`'s palette, a
--- role left empty where the map asks for no fill.
---@param variant { name: string, palette: table<string, string>, overrides: table<string, string> }
local function write_theme(variant)
  local colors = {}
  for role, source in pairs(ROLES) do
    local key = variant.overrides[role] or source
    colors[role] = key and variant.palette[key] or ''
  end
  pcall(vim.fn.writefile, { vim.json.encode { name = variant.name, colors = colors } }, vim.fs.joinpath(themes_dir(), variant.name .. '.json'))
end

--- The `--config` pair for an `omp` argv, the themes and the overlay written
--- first. Safe to call per launch: both are rewritten every time, so an edit
--- to the colors above cannot be shadowed by a stale copy.
---@return string[]
function M.argv()
  pcall(vim.fn.mkdir, themes_dir(), 'p')
  for _, variant in ipairs(VARIANTS) do
    write_theme(variant)
  end
  local file = overlay_path()
  pcall(vim.fn.mkdir, vim.fs.dirname(file), 'p')
  pcall(vim.fn.writefile, {
    'theme:',
    '  dark: nvim-mocha',
    '  light: nvim-latte',
    -- the status line is the one band omp fills from a setting rather than a
    -- color, and nvim's own (lualine, foreground only) has no fill either
    'statusLine:',
    '  transparent: true',
    'tui:',
    '  resizeScrollback: preserve',
  }, file)
  return { '--config', file }
end

return M
