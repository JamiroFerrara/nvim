return {
  'hrsh7th/nvim-cmp',
  enabled = true,
  event = {
    'InsertEnter',
  },
  lazy = true,
  opts = function(_, opts)
    -- {{{ opts function begins and overrides LazyVim default behavior.

    local cmp = require 'cmp'
    local luasnip = require 'luasnip'

    -- Register the buffer-preview source before any cmdline setup references it.
    local buffer_preview = require 'helpers.cmp_buffer_preview'
    cmp.register_source('buffer_preview', buffer_preview.new())
    buffer_preview.setup()

    -- org-roam `[[` completion: node titles and aliases, and creating the node
    -- when the typed text is not one (helpers/org/roam_cmp.lua). Available
    -- only for org buffers inside the roam directory.
    cmp.register_source('roam', require('helpers.org.roam_cmp').new())

    -- --------------------------------------------------------------------- }}}
    -- {{{ Confirmation options

    local confirm_opts = {
      -- behavior = cmp.ConfirmBehavior.Select,
      behavior = cmp.ConfirmBehavior.Replace,
      select = true,
    }
    -- --------------------------------------------------------------------- }}}
    -- {{{ Add boarders to completion windows.

    local window = {
      completion = {
        border = 'rounded',
        winhighlight = 'Normal:@text,FloatBorder:FloatBorder,CursorLine:PmenuSel,Search:@text',
        scrollbar = false,
      },
      documentation = {
        border = 'rounded',
        winhighlight = 'Normal:@text,FloatBorder:FloatBorder,CursorLine:PmenuSel,Search:@text',
        scrollbar = false,
      },
    }

    -- --------------------------------------------------------------------- }}}
    -- {{{ Setup filetype and cmdline preferences.

    cmp.setup.filetype('gitcommit', {
      sources = cmp.config.sources {
        { name = 'fugitive' },
        { name = 'buffer' },
        { name = 'spell' },
      },
    })

    cmp.setup.filetype('sql', {
      sources = cmp.config.sources {
        { name = 'vim-dadbod-completion' },
        { name = 'luasnip', option = { show_autosnippets = true } },
        { name = 'buffer' },
      },
    })

    cmp.setup.cmdline({ '/', '?' }, {
      mapping = cmp.mapping.preset.cmdline({
        ['<C-j>'] = {
          c = function(fallback)
            if cmp.visible() then
              cmp.select_next_item()
            else
              fallback()
            end
          end,
        },
        ['<C-k>'] = {
          c = function(fallback)
            if cmp.visible() then
              cmp.select_prev_item()
            else
              fallback()
            end
          end,
        },
      }),
      sources = {
        { name = 'buffer' },
      },
    })

    -- Cmdline navigation keys that also drive the live buffer preview.
    local function cmdline_nav(next, opts)
      opts = opts or {}
      return {
        c = function(fallback)
          if cmp.visible() then
            if next then
              cmp.select_next_item()
            else
              cmp.select_prev_item()
            end
            buffer_preview.preview_active()
          elseif opts.complete then
            cmp.complete()
            buffer_preview.schedule_preview()
          else
            fallback()
          end
        end,
      }
    end

    cmp.setup.cmdline(':', {
      mapping = cmp.mapping.preset.cmdline({
        ['<C-z>'] = cmdline_nav(true, { complete = true }),
        ['<Tab>'] = cmdline_nav(true, { complete = true }),
        ['<S-Tab>'] = cmdline_nav(false, { complete = true }),
        ['<C-n>'] = cmdline_nav(true),
        ['<C-p>'] = cmdline_nav(false),
        ['<C-j>'] = cmdline_nav(true),
        ['<C-k>'] = cmdline_nav(false),
      }),
      sources = cmp.config.sources({
        { name = 'path' },
        { name = 'buffer_preview' },
      }, {
        { name = 'cmdline', option = { ignore_cmds = { 'Man', "!'", 'buffer', 'sbuffer', 'bdelete', 'bwipeout', 'bunload' } } },
      }),
    })

    luasnip.config.setup {
      enable_autosnippets = true,
    }

    -- --------------------------------------------------------------------- }}}
    -- {{{ Has words before

    local function has_words_before()
      local line, col = (unpack or table.unpack)(vim.api.nvim_win_get_cursor(0))
      return col ~= 0 and vim.api.nvim_buf_get_lines(0, line - 1, line, true)[1]:sub(col, col):match '%s' == nil
    end

    local check_backspace = function()
      local col = vim.fn.col '.' - 1
      return col == 0 or vim.fn.getline('.'):sub(col, col):match '%s'
    end

    -- --------------------------------------------------------------------- }}}
    -- {{{ lsp kind icons

    local kind_icons = {
      Array = ' ',
      Boolean = ' ',
      Calc = ' ',
      Class = ' ',
      Codium = '',
      Color = ' ',
      Constant = ' ',
      Constructor = '',
      Control = '',
      Copilot = ' ',
      Enum = '',
      EnumMember = '',
      Event = '',
      Field = ' ',
      File = ' ',
      Folder = '󰉋 ',
      Function = ' ',
      Interface = ' ',
      Key = ' ',
      Keyword = '',
      Method = ' ',
      Module = '',
      Namespace = ' ',
      Null = '󰟢 ',
      Number = ' ',
      Object = ' ',
      Operator = ' ',
      Package = ' ',
      Property = '',
      Reference = ' ',
      Snippet = ' ',
      Spell = ' ',
      String = ' ',
      Struct = ' ',
      TabNine = ' ',
      Text = ' ',
      TypeParameter = ' ',
      Unit = '',
      Value = ' ',
      Variable = 'β',
      Vsnip = ' ',
      buffer = '',
      calc = ' ',
      nvim_lsp = '',
      path = '',
      spell = ' ',
      vsnip = ' ',
    }

    -- --------------------------------------------------------------------- }}}
    -- {{{ Snippets

    local snippet = {
      expand = function(args)
        luasnip.lsp_expand(args.body)
      end,
    }

    -- --------------------------------------------------------------------- }}}
    -- {{{ Mappings

    local mapping = {
      ['<C-j>'] = cmp.mapping(function(fallback)
        if cmp.visible() then
          cmp.select_next_item { behavior = cmp.SelectBehavior.Insert }
        elseif luasnip.jumpable(1) then
          luasnip.jump(1)
        else
          fallback()
        end
      end, { 'i', 's' }),
      ['<C-k>'] = cmp.mapping(function(fallback)
        if cmp.visible() then
          cmp.select_prev_item { behavior = cmp.SelectBehavior.Insert }
        elseif luasnip.jumpable(-1) then
          luasnip.jump(-1)
        else
          fallback()
        end
      end, { 'i', 's' }),

      ['<C-n>'] = cmp.mapping.select_next_item { behavior = cmp.SelectBehavior.Insert },
      ['<C-p>'] = cmp.mapping.select_prev_item { behavior = cmp.SelectBehavior.Insert },

      ['<C-c>'] = cmp.mapping { i = cmp.mapping.abort(), c = cmp.mapping.close() },

      ['<CR>'] = cmp.mapping.confirm { select = true },

      ['<Tab>'] = cmp.mapping(function(fallback)
        if cmp.visible() then
          cmp.select_next_item()
        -- elseif luasnip.expandable() then
        --   luasnip.expand()
        elseif luasnip.expand_or_jumpable() then
          luasnip.expand_or_jump()
        elseif check_backspace() then
          fallback()
        elseif has_words_before() then
          cmp.complete()
        else
          fallback()
        end
      end, { 'i', 's' }),

      ['<S-Tab>'] = cmp.mapping(function(fallback)
        if cmp.visible() then
          cmp.select_prev_item()
        elseif luasnip.jumpable(-1) then
          luasnip.jump(-1)
        else
          fallback()
        end
      end, { 'i', 's' }),
    }

    -- --------------------------------------------------------------------- }}}
    -- {{{ Source mapping and formatting

    local source_mapping = {
      spell = '[Spell]',
      buffer = '[Buffer]',
      calc = '[calc]',
      luasnip = '[Snippet]',
      nvim_lsp = '[LSP]',
      nvim_lua = '[Lua]',
      path = '[Path]',
      roam = '[Roam]',
    }

    local formatting = {
      fields = { 'kind', 'abbr', 'menu' },
      format = function(entry, vim_item)
        vim_item.kind = string.format('%s', kind_icons[vim_item.kind])
        vim_item.menu = (source_mapping)[entry.source.name]
        return vim_item
      end,
    }

    -- --------------------------------------------------------------------- }}}
    -- {{{ Sources

    local sources = {
      { name = 'spell', keyword_length = 4, max_item_count = 10, priority = 450 },
      { name = 'buffer', keyword_length = 3, max_item_count = 10, prioirty = 500 },
      { name = 'calc', keyword_length = 3, max_item_count = 10, priority = 250 },
      { name = 'luasnip', keyword_length = 1, max_item_count = 10, prioirty = 825 },
      { name = 'nvim_lsp', keyword_length = 1, max_item_count = 10, priority = 900 },
      { name = 'nvim_lua', keyword_length = 1, max_item_count = 10, priority = 800 },
      { name = 'path', keyword_length = 3, max_item_count = 20, prioirty = 250 },
      { name = 'roam', priority = 950 },
      { name = 'vim-dadbod-completion' },
    }

    -- --------------------------------------------------------------------- }}}
    -- {{{ Update the function argument opts with local choices made.

    opts.confirm_opts = confirm_opts
    opts.formatting = formatting
    opts.mapping = mapping
    opts.snippet = snippet
    opts.sources = sources
    opts.window = window

    -- --------------------------------------------------------------------- }}}
  end,

  config = function(_, opts)
    for _, source in ipairs(opts.sources) do
      source.group_index = source.group_index or 1
    end
    require('cmp').setup(opts)
  end,
}
