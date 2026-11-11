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

--- Follow a fingerprinted link: resolve the path, migrate the line, hand the
--- plain `file:path::line` to the opener org.nvim and this config already
--- wrap -- or say why nothing opened.
---@param open function the opener being wrapped
---@param links table `org.links`
---@param target string
---@param opts table?
---@return boolean|nil opened
local function follow(open, links, target, opts)
  local path, line, fp = target:match(TARGET)
  if not path then
    return nil
  end
  opts = opts or {}
  local bufnr = opts.bufnr or vim.api.nvim_get_current_buf()
  local full = links.file_link_path(path, bufnr)
  local at = M.locate(full, tonumber(line), fp)
  if not at then
    require('org.utils').error(('the code this link names is no longer in %s (line %s)'):format(vim.fn.fnamemodify(full, ':~'), line))
    return nil
  end
  if at ~= tonumber(line) then
    vim.notify(('code moved: %s:%s -> %d'):format(vim.fn.fnamemodify(full, ':~'), line, at), vim.log.levels.INFO)
  end
  return open(('file:%s::%d'):format(path, at), opts)
end

function M.setup()
  -- org.nvim's open is the one door every link follow goes through, so the
  -- wrapper is put there, after the module loads, the way helpers/org/entry
  -- puts its own
  require('org.lazy').on_load('org.links', 'source_links', function(links)
    local open = links.open
    links.open = function(target, opts)
      if type(target) ~= 'string' or not target:match(TARGET) then
        return open(target, opts)
      end
      local ok, opened = pcall(follow, open, links, target, opts)
      if not ok then
        -- a link that cannot be checked still opens: saying so beats a door
        -- that stops working on an unexpected target
        require('org.utils').warn('org-source: ' .. tostring(opened))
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
