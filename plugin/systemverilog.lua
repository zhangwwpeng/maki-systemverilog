local SV_EXTS = { sv = true, svh = true, svi = true, v = true, vh = true }

maki.api.set_slot("index.languages", function(prev, file)
  local specs, err = prev(file)
  specs = specs or { err }
  if file.ext and SV_EXTS[file.ext] then
    local ok, add_err = maki.treesitter.language.add("systemverilog")
    if ok then
      maki.treesitter.language.register("systemverilog", { "sv", "svh", "svi", "v", "vh" })
    end
    table.insert(specs, ok and require("systemverilog.spec") or add_err)
  end
  return specs
end)
