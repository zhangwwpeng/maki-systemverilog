# maki-systemverilog

SystemVerilog / Verilog language pack for [Maki](https://maki.sh) (`index` tool), powered by [tree-sitter-systemverilog](https://github.com/gmlarumbe/tree-sitter-systemverilog).

## Supported extensions

`.sv`, `.svh`, `.svi`, `.v`, `.vh`

## Indexed constructs

- **RTL / Verilog**: `module` (ANSI & non-ANSI), `parameter` / `localparam` / `type` parameters, sub-module instantiations (`impls`), `generate` blocks (`if` / `case` / `for`), `function`, `task`, `typedef`, `property`, `sequence`
- **Interface**: `interface` (ANSI & non-ANSI), `modport`, `clocking`, tasks/functions inside interfaces
- **UVM / SystemVerilog**: `package`, `program`, `class` (with `extends`), `interface class`, nested classes, class fields/methods/`new`/`extern`/constraints/`covergroup`/class-scope `typedef` & `localparam`, out-of-class `cls::method` & `cls::new`
- **Preprocessor & imports**: `` `include "..." ``, `` `include <...> ``, `import pkg::*;`, `` `define ``

## Install

Add to `~/.config/maki/init.lua`:

```lua
maki.pack.add({ "https://github.com/zhangwwpeng/maki-systemverilog" })
```

Then run `/reload` in Maki.
