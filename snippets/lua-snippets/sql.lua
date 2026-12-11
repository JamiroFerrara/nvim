local ls = require 'luasnip'
local s = ls.s
local i = ls.i
local fmt = require('luasnip.extras.fmt').fmt

local snippets, autosnippets = {}, {}

local function auto(trig, body, nodes)
  table.insert(autosnippets, s({ trig = trig, snippetType = 'autosnippet', wordTrig = false }, fmt(body, nodes)))
end

auto(';sel', 'SELECT {}\nFROM {}\nWHERE {}', { i(1, '*'), i(2, 'table'), i(0, '1 = 1') })
auto(';top', 'SELECT TOP ({}) {}\nFROM {}', { i(1, '200'), i(2, '*'), i(0, 'table') })
auto(';cnt', 'SELECT COUNT(*) FROM {}', { i(0, 'table') })
auto(';ins', 'INSERT INTO {} ({})\nVALUES ({})', { i(1, 'table'), i(2, 'cols'), i(0, 'vals') })
auto(';upd', 'UPDATE {}\nSET {}\nWHERE {}', { i(1, 'table'), i(2, 'col = val'), i(0, 'id = 1') })
auto(';del', 'DELETE FROM {}\nWHERE {}', { i(1, 'table'), i(0, 'id = 1') })
auto(';lj', 'LEFT JOIN {} {} ON {}.{} = {}.{}', { i(1, 'table'), i(2, 'alias'), i(3, 'alias'), i(4, 'id'), i(5, 'other'), i(6, 'table_id') })
auto(';ij', 'INNER JOIN {} {} ON {}.{} = {}.{}', { i(1, 'table'), i(2, 'alias'), i(3, 'alias'), i(4, 'id'), i(5, 'other'), i(6, 'table_id') })
auto(';grp', 'GROUP BY {}', { i(0, 'col') })
auto(';ord', 'ORDER BY {} DESC', { i(0, 'col') })
auto(';cte', 'WITH {} AS (\n\t{}\n)\nSELECT * FROM {}', { i(1, 'name'), i(2, 'SELECT 1'), i(0, 'name') })
auto(';case', 'CASE\n\tWHEN {} THEN {}\n\tELSE {}\nEND', { i(1, 'cond'), i(2, 'a'), i(0, 'b') })
auto(';exi', 'EXISTS (SELECT 1 FROM {} WHERE {})', { i(1, 'table'), i(0, 'cond') })
auto(';nex', 'NOT EXISTS (SELECT 1 FROM {} WHERE {})', { i(1, 'table'), i(0, 'cond') })
auto(';cols', "SELECT column_name, data_type\nFROM information_schema.columns\nWHERE table_name = '{}'", { i(0, 'table') })

return snippets, autosnippets
