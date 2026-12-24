return function(U)
  local S = U.SECTION
  local MAX_PORTS_PER_DIR = 12
  local MAX_SIGNALS = 24
  local MAX_ALWAYS = 20
  local MAX_ALWAYS_LHS = 6

  local function text(node, src)
    return U.get_text(node, src)
  end

  local function first_id(node, src)
    if not node then return nil end
    local nt = node:type()
    if nt == "simple_identifier" or nt == "escaped_identifier" then
      return text(node, src)
    end
    for i = 0, node:named_child_count() - 1 do
      local c = node:named_child(i)
      local id = first_id(c, src)
      if id then return id end
    end
    return nil
  end

  local function collect_always_lhs(node, src)
    local seen = {}
    local list = {}
    local function visit(n)
      local nt = n:type()
      if nt == "nonblocking_assignment" or nt == "operator_assignment" then
        local lhs = n:named_child(0)
        local id = first_id(lhs, src)
        if id and not seen[id] then
          seen[id] = true
          table.insert(list, id)
        end
        return
      end
      for i = 0, n:named_child_count() - 1 do
        visit(n:named_child(i))
      end
    end
    visit(node)
    if #list == 0 then return nil end
    local shown = {}
    local limit = math.min(#list, MAX_ALWAYS_LHS)
    for i = 1, limit do shown[i] = list[i] end
    local res = table.concat(shown, ", ")
    if #list > MAX_ALWAYS_LHS then
      res = res .. ", ... (+" .. (#list - MAX_ALWAYS_LHS) .. " more)"
    end
    return res
  end

  local function field_text(node, name, src)
    local f = node:field(name)
    if f and f[1] then
      return text(f[1], src)
    end
    return nil
  end

  local function collect_ports(header, src, ports)
    local port_list = U.find_child(header, "list_of_port_declarations")
    if not port_list then return end
    local s, e = U.line_start(port_list), U.line_end(port_list)
    if not ports.start_line or s < ports.start_line then ports.start_line = s end
    if not ports.end_line or e > ports.end_line then ports.end_line = e end

    local cur_dir = "port"
    for i = 0, port_list:named_child_count() - 1 do
      local item = port_list:named_child(i)
      if item:type() == "ansi_port_declaration" then
        local dir_node = U.find_child(item, "port_direction")
        if not dir_node then
          for j = 0, item:named_child_count() - 1 do
            local sub = item:named_child(j)
            local st = sub:type()
            if st == "variable_port_header" or st == "net_port_header" or st == "interface_port_header" then
              dir_node = U.find_child(sub, "port_direction")
              if not dir_node and st == "interface_port_header" then
                cur_dir = "interface"
              end
            end
          end
        end
        if dir_node then
          cur_dir = text(dir_node, src)
        end
        local pname = field_text(item, "port_name", src) or first_id(item, src)
        if pname then
          ports.by_dir[cur_dir] = ports.by_dir[cur_dir] or {}
          table.insert(ports.by_dir[cur_dir], pname)
        end
      end
    end
  end

  local function collect_nonansi_port(node, src, ports)
    local s, e = U.line_start(node), U.line_end(node)
    if not ports.start_line or s < ports.start_line then ports.start_line = s end
    if not ports.end_line or e > ports.end_line then ports.end_line = e end
    for i = 0, node:named_child_count() - 1 do
      local c = node:named_child(i)
      local ct = c:type()
      local dir = nil
      if ct == "input_declaration" then dir = "input"
      elseif ct == "output_declaration" then dir = "output"
      elseif ct == "inout_declaration" then dir = "inout"
      elseif ct == "ref_declaration" then dir = "ref"
      elseif ct == "interface_port_declaration" then dir = "interface"
      end
      if dir then
        local list = U.find_child(c, "list_of_port_identifiers")
          or U.find_child(c, "list_of_variable_port_identifiers")
          or U.find_child(c, "list_of_variable_identifiers")
          or U.find_child(c, "list_of_interface_identifiers")
        if list then
          ports.by_dir[dir] = ports.by_dir[dir] or {}
          for j = 0, list:named_child_count() - 1 do
            local child = list:named_child(j)
            local ch_t = child:type()
            if ch_t == "simple_identifier" or ch_t == "escaped_identifier" then
              table.insert(ports.by_dir[dir], text(child, src))
            elseif ch_t ~= "unpacked_dimension" and ch_t ~= "constant_expression" then
              local id = field_text(child, "name", src) or first_id(child, src)
              if id then table.insert(ports.by_dir[dir], id) end
            end
          end
        end
      end
    end
  end

  local function format_ports(ports)
    if not ports.start_line then return nil end
    local order = { "input", "output", "inout", "ref", "interface", "port" }
    local lines = { "ports: " .. U.format_range(ports.start_line, ports.end_line) }
    for _, dir in ipairs(order) do
      local list = ports.by_dir[dir]
      if list and #list > 0 then
        local shown = {}
        local limit = math.min(#list, MAX_PORTS_PER_DIR)
        for i = 1, limit do shown[i] = list[i] end
        local line = "  " .. dir .. " " .. table.concat(shown, ", ")
        if #list > MAX_PORTS_PER_DIR then
          line = line .. ", ... (+" .. (#list - MAX_PORTS_PER_DIR) .. " more)"
        end
        table.insert(lines, line)
      end
    end
    if #lines == 1 then return nil end
    return table.concat(lines, "\n")
  end

  local function format_signals(sigs)
    if not sigs.start_line or #sigs.names == 0 then return nil end
    local shown = {}
    local limit = math.min(#sigs.names, MAX_SIGNALS)
    for i = 1, limit do shown[i] = sigs.names[i] end
    local line = "  " .. table.concat(shown, ", ")
    if #sigs.names > MAX_SIGNALS then
      line = line .. ", ... (+" .. (#sigs.names - MAX_SIGNALS) .. " more)"
    end
    return "signals: " .. U.format_range(sigs.start_line, sigs.end_line) .. "\n" .. line
  end

  local function format_always(blocks)
    if #blocks == 0 then return nil end
    local lines = { "always:" }
    local limit = math.min(#blocks, MAX_ALWAYS)
    for i = 1, limit do
      table.insert(lines, "  " .. blocks[i])
    end
    if #blocks > MAX_ALWAYS then
      table.insert(lines, "  ... (+" .. (#blocks - MAX_ALWAYS) .. " more)")
    end
    return table.concat(lines, "\n")
  end

  local function add_param_assignments(node, src, entries)
    for i = 0, node:named_child_count() - 1 do
      local c = node:named_child(i)
      local ct = c:type()
      if ct == "list_of_param_assignments" then
        for j = 0, c:named_child_count() - 1 do
          local pa = c:named_child(j)
          if pa:type() == "param_assignment" then
            local id = first_id(pa, src)
            if id then table.insert(entries, U.new_entry(S.Constant, pa, id)) end
          end
        end
      elseif ct == "type_parameter_declaration" then
        local lta = U.find_child(c, "list_of_type_assignments")
        if lta then
          for j = 0, lta:named_child_count() - 1 do
            local ta = lta:named_child(j)
            if ta:type() == "type_assignment" then
              local id = first_id(ta, src)
              if id then table.insert(entries, U.new_entry(S.Type, ta, id)) end
            end
          end
        end
      end
    end
  end

  local function extract(source, root, _parser)
    local entries = {}
    local ports = { by_dir = {} }
    local signals = { names = {} }
    local always_blocks = {}

    local function add_signal(node, name)
      if not name then return end
      local s, e = U.line_start(node), U.line_end(node)
      if not signals.start_line or s < signals.start_line then signals.start_line = s end
      if not signals.end_line or e > signals.end_line then signals.end_line = e end
      table.insert(signals.names, name)
    end

    local function walk(node, container)
      local t = node:type()

      if t == "include_compiler_directive" then
        local qs = U.find_child(node, "quoted_string")
        local sl = U.find_child(node, "system_lib_string")
        local p = nil
        if qs then
          local item = U.find_child(qs, "quoted_string_item")
          p = item and text(item, source) or text(qs, source)
        elseif sl then
          p = text(sl, source)
        end
        if p then
          table.insert(entries, U.new_import_entry(node, { { p } }, nil))
        end
        return

      elseif t == "package_import_declaration" then
        local paths = {}
        for i = 0, node:named_child_count() - 1 do
          local c = node:named_child(i)
          if c:type() == "package_import_item" then
            table.insert(paths, { text(c, source) })
          end
        end
        if #paths > 0 then
          table.insert(entries, U.new_import_entry(node, paths, nil))
        end
        return

      elseif t == "text_macro_definition" then
        local mn = U.find_child(node, "text_macro_name")
        local id = first_id(mn, source)
        if id then table.insert(entries, U.new_entry(S.Macro, node, id)) end
        return

      elseif t == "package_declaration" then
        local name = field_text(node, "name", source)
        if name then table.insert(entries, U.new_entry(S.Module, node, name)) end

      elseif t == "module_declaration" or t == "program_declaration" then
        local hdr = U.find_child(node, "module_ansi_header")
          or U.find_child(node, "module_nonansi_header")
          or U.find_child(node, "program_ansi_header")
          or U.find_child(node, "program_nonansi_header")
        if hdr then
          local name = field_text(hdr, "name", source)
          if name then table.insert(entries, U.new_entry(S.Module, node, name)) end
          collect_ports(hdr, source, ports)
        end

      elseif t == "port_declaration" then
        collect_nonansi_port(node, source, ports)
        return

      elseif t == "interface_declaration" then
        local hdr = U.find_child(node, "interface_ansi_header") or U.find_child(node, "interface_nonansi_header")
        local name = hdr and field_text(hdr, "name", source)
        local entry = name and U.new_entry(S.Trait, node, name) or nil
        if entry then table.insert(entries, entry) end
        if hdr then collect_ports(hdr, source, ports) end
        for i = 0, node:named_child_count() - 1 do
          walk(node:named_child(i), entry)
        end
        return

      elseif t == "interface_class_declaration" then
        local name = field_text(node, "name", source)
        local entry = name and U.new_entry(S.Trait, node, name) or nil
        if entry then table.insert(entries, entry) end
        for i = 0, node:named_child_count() - 1 do
          walk(node:named_child(i), entry)
        end
        return

      elseif t == "class_declaration" then
        local name = field_text(node, "name", source)
        local base = U.find_child(node, "class_type")
        local label = name
        if label and base then
          label = label .. " " .. U.truncate(U.compact_ws(text(base, source)), 60)
        end
        local entry = label and U.new_entry(S.Class, node, label) or nil
        if entry then table.insert(entries, entry) end
        for i = 0, node:named_child_count() - 1 do
          walk(node:named_child(i), entry)
        end
        return

      elseif t == "modport_declaration" and container then
        for i = 0, node:named_child_count() - 1 do
          local mi = node:named_child(i)
          if mi:type() == "modport_item" then
            local id = first_id(mi, source)
            if id then table.insert(container.children, id) end
          end
        end
        return

      elseif t == "clocking_declaration" and container then
        local name = field_text(node, "name", source)
        if name then table.insert(container.children, name) end
        return

      elseif t == "class_property" and container then
        local dd = U.find_child(node, "data_declaration")
        if dd then
          local td = U.find_child(dd, "type_declaration")
          if td then
            local tn = field_text(td, "type_name", source)
            if tn then table.insert(entries, U.new_entry(S.Type, td, tn)) end
          else
            local lv = U.find_child(dd, "list_of_variable_decl_assignments")
            if lv then
              for i = 0, lv:named_child_count() - 1 do
                local vda = lv:named_child(i)
                local vn = field_text(vda, "name", source) or first_id(vda, source)
                if vn then table.insert(container.children, vn) end
              end
            end
          end
        end
        return

      elseif t == "constraint_declaration" and container then
        local id = first_id(node, source)
        if id then table.insert(container.children, id) end
        return

      elseif t == "covergroup_declaration" then
        local name = field_text(node, "name", source)
        if name then
          if container then
            table.insert(container.children, name)
          else
            table.insert(entries, U.new_entry(S.Type, node, name))
          end
        end
        return

      elseif t == "class_method" and container then
        for i = 0, node:named_child_count() - 1 do
          local c = node:named_child(i)
          local ct = c:type()
          if ct == "class_constructor_declaration" or ct == "class_constructor_prototype" then
            table.insert(container.children, U.ranged("new", U.format_range(U.line_start(c), U.line_end(c))))
          elseif ct == "function_declaration" then
            local fb = U.find_child(c, "function_body_declaration")
            local fn = fb and field_text(fb, "name", source)
            if fn then table.insert(container.children, U.ranged(fn, U.format_range(U.line_start(c), U.line_end(c)))) end
          elseif ct == "task_declaration" then
            local tb = U.find_child(c, "task_body_declaration")
            local tn = tb and field_text(tb, "name", source)
            if tn then table.insert(container.children, U.ranged(tn, U.format_range(U.line_start(c), U.line_end(c)))) end
          elseif ct == "function_prototype" or ct == "task_prototype" then
            local pn = field_text(c, "name", source)
            if pn then table.insert(container.children, U.ranged(pn, U.format_range(U.line_start(c), U.line_end(c)))) end
          end
        end
        return

      elseif t == "type_declaration" then
        local tn = field_text(node, "type_name", source)
        if tn then table.insert(entries, U.new_entry(S.Type, node, tn)) end
        return

      elseif t == "type_parameter_declaration" then
        local lta = U.find_child(node, "list_of_type_assignments")
        if lta then
          for i = 0, lta:named_child_count() - 1 do
            local id = first_id(lta:named_child(i), source)
            if id then table.insert(entries, U.new_entry(S.Type, lta:named_child(i), id)) end
          end
        end
        return

      elseif t == "local_parameter_declaration" or t == "parameter_declaration" then
        add_param_assignments(node, source, entries)
        return

      elseif t == "parameter_port_list" or t == "parameter_port_declaration" then
        local lpa = U.find_child(node, "list_of_param_assignments")
        if lpa then
          for j = 0, lpa:named_child_count() - 1 do
            local pa = lpa:named_child(j)
            if pa:type() == "param_assignment" then
              local id = first_id(pa, source)
              if id then table.insert(entries, U.new_entry(S.Constant, pa, id)) end
            end
          end
        end
        -- also descend into parameter_port_declaration children

      elseif t == "module_instantiation" then
        local itype = field_text(node, "instance_type", source)
        if itype then
          for i = 0, node:named_child_count() - 1 do
            local hi = node:named_child(i)
            if hi:type() == "hierarchical_instance" then
              local noi = U.find_child(hi, "name_of_instance")
              local iname = first_id(noi, source)
              if iname then
                table.insert(entries, U.new_entry(S.Impl, node, itype .. " " .. iname))
              end
            end
          end
        end
        return

      elseif t == "class_constructor_declaration" then
        local cs = U.find_child(node, "class_scope")
        if cs then
          table.insert(entries, U.new_entry(S.Function, node, text(cs, source) .. "new"))
        end
        return

      elseif t == "function_declaration" then
        local fb = U.find_child(node, "function_body_declaration")
        if fb then
          local fn = field_text(fb, "name", source)
          local cs = U.find_child(fb, "class_scope")
          if fn then
            table.insert(entries, U.new_entry(S.Function, node, (cs and text(cs, source) or "") .. fn))
          end
        end
        return

      elseif t == "task_declaration" then
        local tb = U.find_child(node, "task_body_declaration")
        if tb then
          local tn = field_text(tb, "name", source)
          local cs = U.find_child(tb, "class_scope")
          if tn then
            table.insert(entries, U.new_entry(S.Function, node, (cs and text(cs, source) or "") .. tn))
          end
        end
        return

      elseif t == "function_prototype" or t == "task_prototype" then
        local pn = field_text(node, "name", source)
        if pn then table.insert(entries, U.new_entry(S.Function, node, pn)) end
        return

      elseif t == "property_declaration" or t == "sequence_declaration" then
        local name = field_text(node, "name", source)
        if name then table.insert(entries, U.new_entry(S.Function, node, name)) end
        return

      elseif t == "always_construct" then
        local raw = text(node, source)
        local first_line = raw:match("^[^\r\n]+") or "always"
        first_line = U.compact_ws(first_line:gsub("%s+begin.*$", ""))
        first_line = U.truncate(first_line, 50)
        local lhs = collect_always_lhs(node, source)
        local entry = first_line .. " " .. U.format_range(U.line_start(node), U.line_end(node))
        if lhs then entry = entry .. " -> " .. lhs end
        table.insert(always_blocks, entry)
        return

      elseif t == "net_declaration" then
        local ln = U.find_child(node, "list_of_net_decl_assignments")
        if ln then
          for i = 0, ln:named_child_count() - 1 do
            local nda = ln:named_child(i)
            local id = field_text(nda, "name", source) or first_id(nda, source)
            add_signal(nda, id)
          end
        end
        return

      elseif t == "data_declaration" and not container then
        local lv = U.find_child(node, "list_of_variable_decl_assignments")
        if lv then
          for i = 0, lv:named_child_count() - 1 do
            local vda = lv:named_child(i)
            local id = field_text(vda, "name", source) or first_id(vda, source)
            add_signal(vda, id)
          end
          return
        end
      end

      for i = 0, node:named_child_count() - 1 do
        walk(node:named_child(i), container)
      end
    end

    walk(root, nil)

    local skeleton = U.format_skeleton(entries, nil, nil, "::")
    local extra_head = {}
    local port_block = format_ports(ports)
    if port_block then table.insert(extra_head, port_block) end
    local sig_block = format_signals(signals)
    if sig_block then table.insert(extra_head, sig_block) end
    local always_block = format_always(always_blocks)

    if #extra_head > 0 then
      local head_str = table.concat(extra_head, "\n\n")
      if skeleton and #skeleton > 0 then
        local mod_end = skeleton:find("\n\n")
        if skeleton:sub(1, 4) == "mod:" and mod_end then
          skeleton = skeleton:sub(1, mod_end + 1) .. head_str .. "\n\n" .. skeleton:sub(mod_end + 2)
        else
          skeleton = head_str .. "\n\n" .. skeleton
        end
      else
        skeleton = head_str
      end
    end
    if always_block then
      if skeleton and #skeleton > 0 then
        skeleton = skeleton .. "\n\n" .. always_block
      else
        skeleton = always_block
      end
    end
    return skeleton
  end

  return {
    version = 1,
    parser = "systemverilog",
    extract = extract,
  }
end
