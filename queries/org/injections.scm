; Parse every `#+begin_src <lang>` block body as `<lang>`, so its highlighting
; is the same the buffer would get in a file of that language. The parameter
; right after the block name is the language; `(expr) @injection.language`
; is anchored to it, so `:tangle md` on another parameter is not mistaken for
; it, and Neovim resolves the text through its filetype -> language mapping
; (e.g. `sh` -> `bash`, `cs` -> `c_sharp`).
;
; Markdown is the one block rendered as well as highlighted: render-markdown
; installs itself for a markdown language tree, which is what gives a
; `#+begin_src markdown` block the rendering a .md file gets.
;
; PHP has two grammars and the block picks between them: `php` parses a whole
; file, so a body with no `<?php` opening tag is plain HTML text to it and
; nothing inside the block is highlighted. A note quotes the snippet, not the
; file, so a tagless body is parsed as `php_only` -- the same grammar without
; the HTML part -- and a body that carries the tag keeps `php`, the mixed
; template grammar. `php_only` is listed in the treesitter config's
; `ensure_installed` for exactly this.
(block
  name: (expr) @_name
  . (expr) @injection.language
  contents: (contents) @injection.content
  (#eq? @_name "src")
  (#not-lua-match? @injection.language "^[pP][hH][pP]$")
  (#set! injection.include-children))

(block
  name: (expr) @_name
  . (expr) @injection.language
  contents: (contents) @injection.content
  (#eq? @_name "src")
  (#lua-match? @injection.language "^[pP][hH][pP]$")
  (#lua-match? @injection.content "^%s*<%?[pP][hH][pP]")
  (#set! injection.include-children))

(block
  name: (expr) @_name
  . (expr) @_lang
  contents: (contents) @injection.content
  (#eq? @_name "src")
  (#lua-match? @_lang "^[pP][hH][pP]$")
  (#not-lua-match? @injection.content "^%s*<%?[pP][hH][pP]")
  (#set! injection.language "php_only")
  (#set! injection.include-children))
