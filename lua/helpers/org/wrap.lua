-- Org wraps prose (`lua/autocommands.lua`), but a `#+begin_src` body is code
-- and a `|` table is a grid: wrapping either breaks the alignment it is read
-- by. `wrap` is window-local and org has no per-region option, so the window
-- is unwrapped whenever a src body or a table is on screen -- the cursor
-- alone is not enough, both are usually read with the cursor on the headline
-- above them -- and its previous value restored once the last of them scrolls
-- out. Prose in that same window goes unwrapped too while one is in view: the
-- alternative, wrapping the code or the table, is what this exists to
-- prevent.
--
-- A `markdown` (or `md`, or `org`) body is a document and not code: the vault
-- keeps every agent hand-back inside `#+begin_src markdown`, so its lines are
-- prose and wrap like the rest of the buffer. A `|` table inside one still
-- does not, and neither does a ```` ``` ```` code sample in it.
--
-- The ranges are read from the buffer text and cached per `changedtick`: a
-- cursor move or scroll costs a lookup, a scan only happens after an edit.
local M = {}

local group = vim.api.nvim_create_augroup('org_nowrap', { clear = true })
local cache = {}

local BEGIN = '^%s*#%+begin_src%s*(%S*)'
local END = '^%s*#%+end_src'
local FENCE = '^%s*```'
local ROW = '^%s*|'

--- The languages whose src body is a document, not code: the lines of one
--- wrap. Everything else is code and is kept as written.
local PROSE = { markdown = true, md = true, org = true }

--- Whether org's `wrap` handling applies to `buf`: a real org buffer or its
--- capture/entry scratch (acwrite), not the agenda views or a nofile helper.
---@param buf integer
---@return boolean
local function org_buffer(buf)
  local buftype = vim.bo[buf].buftype
  return vim.bo[buf].filetype == 'org' and (buftype == '' or buftype == 'acwrite')
end

--- The `[first, last]` line pairs that must not wrap in `buf`: the body of
--- every src block whose language is code (its fence lines excluded, an
--- unterminated block running to the last line), the body of every ```` ``` ````
--- fence inside a document block, and every run of contiguous table rows, a
--- document block's table rows included; a code body's lines are never read as
--- table rows.
---@param buf integer
---@return table
local function nowrap_ranges(buf)
  local tick = vim.api.nvim_buf_get_changedtick(buf)
  local hit = cache[buf]
  if hit and hit.tick == tick then
    return hit.ranges
  end
  local ranges = {}
  local start
  local prose
  local fence
  local row_from
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  for i, line in ipairs(lines) do
    local lower = line:lower()
    if start then
      if lower:match(END) then
        if fence and i > fence + 1 then
          ranges[#ranges + 1] = { fence + 1, i - 1 }
        end
        if row_from then
          ranges[#ranges + 1] = { row_from, i - 1 }
          row_from = nil
        end
        if not prose and i > start + 1 then
          ranges[#ranges + 1] = { start + 1, i - 1 }
        end
        start, prose, fence = nil, nil, nil
      elseif fence then
        -- inside a document's code fence: code, never a table
        if line:match(FENCE) then
          if i > fence + 1 then
            ranges[#ranges + 1] = { fence + 1, i - 1 }
          end
          fence = nil
        end
      elseif prose then
        -- a document's own lines wrap; its table is still a grid, and a
        -- fenced code sample in it is still code
        if line:match(FENCE) then
          if row_from then
            ranges[#ranges + 1] = { row_from, i - 1 }
            row_from = nil
          end
          fence = i
        elseif line:match(ROW) then
          row_from = row_from or i
        elseif row_from then
          ranges[#ranges + 1] = { row_from, i - 1 }
          row_from = nil
        end
      end
    elseif lower:match(BEGIN) then
      if row_from then
        ranges[#ranges + 1] = { row_from, i - 1 }
        row_from = nil
      end
      start = i
      prose = PROSE[lower:match(BEGIN)] or nil
    elseif line:match(ROW) then
      row_from = row_from or i
    elseif row_from then
      ranges[#ranges + 1] = { row_from, i - 1 }
      row_from = nil
    end
  end
  if start then
    if fence and #lines > fence then
      ranges[#ranges + 1] = { fence + 1, #lines }
    elseif not prose and #lines > start then
      ranges[#ranges + 1] = { start + 1, #lines }
    end
  end
  if row_from then
    ranges[#ranges + 1] = { row_from, #lines }
  end
  cache[buf] = { tick = tick, ranges = ranges }
  return ranges
end

--- Whether any code or table line intersects the lines the current window
--- displays, even partially.
---@param buf integer
---@return boolean
local function nowrap_in_view(buf)
  local first = vim.fn.line 'w0'
  local last = vim.fn.line 'w$'
  for _, range in ipairs(nowrap_ranges(buf)) do
    if range[1] <= last and range[2] >= first then
      return true
    end
  end
  return false
end

--- Unwrap the window while a src body or a table is on screen, restore its
--- value (whatever the user had, not a hardcoded `true`) once none is.
local function update()
  local buf = vim.api.nvim_get_current_buf()
  if not org_buffer(buf) then
    return
  end
  local saved = vim.w.org_nowrap
  if nowrap_in_view(buf) then
    if saved == nil then
      vim.w.org_nowrap = vim.wo.wrap
      vim.wo.wrap = false
    end
  elseif saved ~= nil then
    vim.wo.wrap = saved
    vim.w.org_nowrap = nil
  end
end

local function restore()
  if vim.w.org_nowrap == nil then
    return
  end
  vim.wo.wrap = vim.w.org_nowrap
  vim.w.org_nowrap = nil
end

function M.setup()
  vim.api.nvim_create_autocmd({
    'FileType',
    'BufEnter',
    'BufWinEnter',
    'WinEnter',
    'CursorMoved',
    'CursorMovedI',
    'TextChanged',
    'TextChangedI',
    'WinScrolled',
    'WinResized',
  }, {
    group = group,
    callback = function(args)
      -- on the buffer/window events the FileType hooks that set `wrap` (and
      -- the startup visibility) have not necessarily run yet: defer to the
      -- end of the loop so the saved value is the buffer's own
      if args.event == 'FileType' or args.event == 'BufEnter' or args.event == 'BufWinEnter' or args.event == 'WinEnter' then
        vim.schedule(update)
      else
        update()
      end
    end,
  })
  vim.api.nvim_create_autocmd({ 'BufLeave', 'WinLeave' }, {
    group = group,
    callback = function()
      if org_buffer(vim.api.nvim_get_current_buf()) then
        restore()
      end
    end,
  })
  vim.api.nvim_create_autocmd('BufWipeout', {
    group = group,
    callback = function(args)
      cache[args.buf] = nil
    end,
  })
end

return M
