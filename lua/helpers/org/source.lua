-- A `file:` link under a code snippet can name the code, not just the line it
-- happened to sit on when it was written:
--
--   [[file:~/x.lua::62#3fa9c1d2e0b4][lua/x.lua:62]]
--
-- The twelve hex characters after `#` are a fingerprint of line 62: the first
-- twelve of the SHA-256 of the line with the blanks around it stripped, so a
-- line fingerprints the same whether the block holding it is indented or
-- flush. Adding code above the snippet moves the line; the fingerprint does
-- not move with it, so following the link looks for the line's text first and
-- falls back to the fingerprint, and the file opens where the code went.
--
-- A fingerprint the file no longer holds is an error, not a miss: the link is
-- pointing at code that has been deleted or rewritten, and opening the file at
-- the old line number would show a reader something other than what the entry
-- claims. The message says which file and which line, and nothing opens.
--
-- Links written before the fingerprint -- `[[file:~/x.lua::62][…]]` -- follow
-- exactly as they did. `:OrgSourceLink` writes one from the file in the
-- current buffer, and `M.link` is the same thing for a script.
local M = {}

-- characters of the SHA-256 kept: 48 bits, enough that two lines of a source
-- tree do not share one by accident
local HEX = 12

--- A link target naming a fingerprinted line: `file:path::62#abcdef123456`.
local TARGET = '^file:(.-)::(%d+)#(%x+)$'

--- The text of a line without the indentation around it.
---@param text string
---@return string
local function trim(text)
  return (text:gsub('^%s+', ''):gsub('%s+$', ''))
end

--- The fingerprint of one line of code.
---@param text string
---@return string
function M.fingerprint(text)
  return trim(vim.fn.sha256(text)):sub(1, HEX)
end

--- The lines of `path`, or nil when it cannot be read.
---@param path string
---@return string[]|nil
local function read(path)
  local ok, lines = pcall(vim.fn.readfile, path)
  if not ok or type(lines) ~= 'table' then
    return nil
  end
  return lines
end

--- Where line `line` of `path` is now: the line itself when it still holds
--- the code, else the line nearest to it whose text fingerprints as `fp`.
--- nil when the file is gone or no line in it fingerprints that way.
---@param path string
---@param line integer
---@param fp string
---@return integer|nil
function M.locate(path, line, fp)
  local lines = read(path)
  if not lines then
    return nil
  end
  if lines[line] and M.fingerprint(lines[line]) == fp then
    return line
  end
  local best
  for i, text in ipairs(lines) do
    if M.fingerprint(text) == fp then
      local distance = math.abs(i - line)
      if not best or distance < best.distance then
        best = { line = i, distance = distance }
      end
    end
  end
  return best and best.line
end

--- The link naming line `line` of `path`, fingerprint and description
--- included: `[[file:~/x.lua::62#3fa9c1d2e0b4][lua/x.lua:62]]`. Errors when
--- the file has no such line -- a link to code that is not there is the thing
--- this form exists to stop.
---@param path string
---@param line integer
---@return string
function M.link(path, line)
  local full = vim.fs.normalize(vim.fn.fnamemodify(vim.fn.expand(path), ':p'))
  local lines = read(full)
  local text = lines and lines[math.floor(line)]
  if not text or trim(text) == '' then
    error(('%s has no code on line %d'):format(full, line), 0)
  end
  local home = vim.fs.normalize(vim.fn.expand '~')
  local target = full
  if full:sub(1, #home + 1) == home .. '/' then
    target = '~' .. full:sub(#home + 1)
  end
  -- the description the vault writes: the path under the directory nvim runs
  -- in, a bare name when the file lives outside it
  local short = vim.fn.fnamemodify(full, ':.')
  if short:sub(1, 1) == '/' or short:sub(1, 3) == '..' then
    short = vim.fs.basename(full)
  end
  return ('[[file:%s::%d#%s][%s:%d]]'):format(target, line, M.fingerprint(text), short, line)
end

--- Put the place a link is followed from on the jump list, so `CTRL-O` comes
--- back to it. A buffer already loaded is shown with `nvim_set_current_buf`,
--- which records no jump; an unloaded one is `:edit`ed, which does. The mark
--- is harmless in the second case: both entries name the same place.
---@param path string the file the link opens
---@param bufnr integer the buffer the link is followed from
local function push_jump(path, bufnr)
  local here = vim.api.nvim_buf_get_name(bufnr)
  if here ~= '' and vim.fs.normalize(here) == vim.fs.normalize(path) then
    return
  end
  vim.api.nvim_buf_call(bufnr, function()
    vim.cmd "normal! m'"
  end)
end

--- The window showing `path`, or nil when no window does.
---@param path string
---@return integer|nil
local function window_of(path)
  local want = vim.fs.normalize(path)
  for _, win in ipairs(vim.api.nvim_list_wins()) do
    local name = vim.api.nvim_buf_get_name(vim.api.nvim_win_get_buf(win))
    if name ~= '' and vim.fs.normalize(name) == want then
      return win
    end
  end
  return nil
end

--- The type, path and search option of a `file:` link target
--- (`file+sys:~/x.lua::62`), or nil when the target is not one.
---@param target string
---@return string|nil kind, string|nil path, string|nil search
local function parse(target)
  local kind, rest = target:match '^(file[^:]*):(.+)$'
  if not kind then
    return nil
  end
  local path, search = rest:match '^(.-)::(.*)$'
  return kind, path or rest, search
end

--- Follow a `file:` link that names a line of a file this config can open in
--- a window: check the code when the link carries a fingerprint, push the
--- jump, visit the file, and put the cursor on the line.
---
--- The line is placed here, not by org.nvim's own numeric search, because that
--- one pushes a second jump from inside the target -- the file's first line --
--- which made `CTRL-O` take two presses to come back to the ticket.
---@param open function the opener being wrapped
---@param links table `org.links`
---@param target string
---@param opts table
---@return boolean|nil opened
local function follow(open, links, target, opts)
  local kind, path, search = parse(target)
  if not kind then
    return nil
  end
  local bufnr = opts.bufnr or vim.api.nvim_get_current_buf()
  local full = links.file_link_path(path, bufnr)
  local line, fp
  if search then
    local number, hex = search:match '^(%d+)#(%x+)$'
    if number then
      line, fp = tonumber(number), hex
    else
      line = tonumber(search)
    end
  end
  if fp then
    local at = M.locate(full, line, fp)
    if not at then
      require('org.utils').error(('the code this link names is no longer in %s (line %s)'):format(vim.fn.fnamemodify(full, ':~'), line))
      -- handled: the link's code is gone, so no other door may open it
      return false
    end
    if at ~= line then
      vim.notify(('code moved: %s:%s -> %d'):format(vim.fn.fnamemodify(full, ':~'), line, at), vim.log.levels.INFO)
    end
    line = at
  end
  if full:match '%.org$' then
    -- an org file opens as its entry (helpers/org/entry.lua): a fingerprint's
    -- line is what it takes, so the line is kept and the fingerprint dropped
    return open(line and ('%s:%s::%d'):format(kind, path, line) or target, opts)
  end
  push_jump(full, bufnr)
  if not line then
    return open(target, opts)
  end
  local opened = open(('%s:%s'):format(kind, path), opts)
  local win = window_of(full)
  if win then
    local last = vim.api.nvim_buf_line_count(vim.api.nvim_win_get_buf(win))
    vim.api.nvim_win_set_cursor(win, { math.max(1, math.min(line, last)), 0 })
  end
  return opened
end

function M.setup()
  -- org.nvim's open is the one door every link follow goes through, so the
  -- wrapper is put there, after the module loads, the way helpers/org/entry
  -- puts its own
  require('org.lazy').on_load('org.links', 'source_links', function(links)
    local open = links.open
    links.open = function(target, opts)
      opts = opts or {}
      if type(target) ~= 'string' then
        return open(target, opts)
      end
      local ok, opened = pcall(follow, open, links, target, opts)
      if not ok then
        -- a link that cannot be read still opens: saying so beats a door that
        -- stops working on an unexpected target
        require('org.utils').warn('org-source: ' .. tostring(opened))
        return open(target, opts)
      end
      if opened == nil then
        -- no line this module can place (a heading search, a link naming no
        -- file): org.nvim's own handling, exactly as before
        return open(target, opts)
      end
      return opened
    end
  end)

  vim.api.nvim_create_user_command('OrgSourceLink', function()
    local path = vim.api.nvim_buf_get_name(0)
    local line = vim.api.nvim_win_get_cursor(0)[1]
    local ok, link = pcall(M.link, path, line)
    if not ok then
      require('org.utils').error(tostring(link))
      return
    end
    vim.fn.setreg('+', link)
    vim.fn.setreg('"', link)
    vim.notify(link, vim.log.levels.INFO)
  end, { desc = 'Yank a link to this line, fingerprint included' })
end

return M
