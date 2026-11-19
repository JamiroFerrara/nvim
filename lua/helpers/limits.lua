-- The open-file ceiling a long session runs into.
--
-- nvim inherits its soft open-file limit from whatever started it, and here
-- that is tmux, which hands every pane 1024. A session accumulates descriptors
-- as it goes -- LSP clients, each `:terminal`'s pty and pipes, the org browser
-- server's connections -- and once the ceiling is reached the first thing to
-- notice is the shada write on exit: "E886: System error while opening ShaDa
-- file ... too many open files". The hard limit here is far higher than the
-- soft one, so lifting the soft one at startup is free and needs no privilege.
--
-- libuv does not expose setrlimit, and the JIT's FFI is the least we can use to
-- reach the two calls that do. The struct is Linux's `struct rlimit`, two
-- unsigned longs, and `RLIMIT_NOFILE` is 7 on every Linux architecture.
local M = {}

local RLIMIT_NOFILE = 7

-- Enough for any session this config can build, far below the hard limit.
local WANT = 65536

---@class nvim_open_files_limit
---@field cur number
---@field max number

--- Raise the soft open-file limit toward WANT, bounded by the hard limit.
--- Does nothing off Linux, or when the hard limit is already the ceiling.
function M.raise_open_files()
  if jit.os ~= 'Linux' then
    return
  end
  local ok, ffi = pcall(require, 'ffi')
  if not ok then
    return
  end
  pcall(
    ffi.cdef,
    [[
    typedef unsigned long rlim_t;
    typedef struct { rlim_t cur, max; } nvim_open_files_limit;
    int getrlimit(int resource, nvim_open_files_limit *rlim);
    int setrlimit(int resource, const nvim_open_files_limit *rlim);
  ]]
  )
  local limit = ffi.new 'nvim_open_files_limit'
  ---@cast limit nvim_open_files_limit
  if ffi.C.getrlimit(RLIMIT_NOFILE, limit) ~= 0 then
    return
  end
  local cur, max = tonumber(limit.cur), tonumber(limit.max)
  local want = math.min(WANT, max)
  if want <= cur then
    return
  end
  limit.cur = want
  ffi.C.setrlimit(RLIMIT_NOFILE, limit)
end

return M
