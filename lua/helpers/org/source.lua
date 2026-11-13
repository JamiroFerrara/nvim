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

-- the marks an entry scratch keeps on the buffer it copies
-- (helpers/org/entry.lua), so a jump taken out of the scratch can name the
-- ticket it stood for
local ENTRY_NS = vim.api.nvim_create_namespace 'org_entry_scratch'

--- Where `CTRL-O` should come back to after a jump out of `bufnr`: the buffer
--- itself, or -- for an entry scratch, which is wiped the moment it is left --
--- the ticket it copies, at the entry's first line.
---@param bufnr integer
---@return integer buf, integer|nil line
local function jump_place(bufnr)
  local src = vim.b[bufnr].org_entry_source
  local mark = vim.b[bufnr].org_entry_mark
  if type(src) == 'number' and vim.api.nvim_buf_is_valid(src) and type(mark) == 'number' then
    local pos = vim.api.nvim_buf_get_extmark_by_id(src, ENTRY_NS, mark, {})
    if pos[1] then
      return src, pos[1] + 1
    end
  end
  return bufnr, nil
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

--- Follow a plain `file:` link that names a line of a file: check the code
--- when the link carries a fingerprint, then visit the file with `:edit +N`.
---
--- org.nvim's own numeric search is not used here for two reasons. It records
--- a jump from inside the target -- the target's first line -- so the first
--- `CTRL-O` was a no-op; and a buffer already loaded is shown with
--- `nvim_set_current_buf`, which records no jump at all, so `CTRL-O` skipped
--- the snippet the second time the same file was opened. `:edit` records the
--- place it leaves, loaded or not, and `+N` puts the cursor on the line.
---
--- The place it leaves is the buffer's own, or the ticket an entry scratch
--- copies: the scratch is wiped as soon as the window shows something else,
--- and a jump into a wiped buffer comes back to nothing.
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
  if kind ~= 'file' or not line or (opts.arg or 0) > 0 then
    -- a `file+sys:`/`file+emacs:` link, one naming no line, or a count asking
    -- for the system app or another window: org.nvim's own handling
    return nil
  end
  if full:match '%.org$' then
    -- an org file opens as its entry (helpers/org/entry.lua): a fingerprint's
    -- line is what it takes, so the line is kept and the fingerprint dropped
    return open(('%s:%s::%d'):format(kind, path, line), opts)
  end
  local stat = vim.uv.fs_stat(full)
  if not stat or stat.type ~= 'file' or path:find '[*?{]' then
    -- a wildcard, a directory's index, a missing file: org.nvim's own handling
    return nil
  end
  local here = vim.api.nvim_buf_get_name(bufnr)
  if here ~= '' and vim.fs.normalize(here) == vim.fs.normalize(full) then
    vim.api.nvim_win_set_cursor(0, { math.min(line, vim.api.nvim_buf_line_count(bufnr)), 0 })
    return true
  end
  local before, at = jump_place(bufnr)
  if at then
    vim.api.nvim_win_set_buf(0, before)
    vim.api.nvim_win_set_cursor(0, { math.min(at, vim.api.nvim_buf_line_count(before)), 0 })
  end
  vim.cmd(('hide edit +%d %s'):format(line, vim.fn.fnameescape(full)))
  return true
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
