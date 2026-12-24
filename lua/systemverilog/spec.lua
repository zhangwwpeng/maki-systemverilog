return function(_U)
  return {
    version = 1,
    parser = "systemverilog",
    import_separator = "::",
    scopes = {
      package_declaration = true,
      package_item = true,
      data_declaration = true,
      module_declaration = true,
      module_item = true,
      module_ansi_header = true,
      module_nonansi_header = true,
      parameter_port_list = true,
      parameter_port_declaration = true,
      generate_region = true,
      generate_block = true,
      conditional_generate_construct = true,
      if_generate_construct = true,
      case_generate_construct = true,
      case_generate_item = true,
      loop_generate_construct = true,
      class_declaration = true,
      class_item = true,
      interface_class_declaration = true,
      interface_class_item = true,
      interface_declaration = true,
      interface_item = true,
      interface_ansi_header = true,
      interface_nonansi_header = true,
      program_declaration = true,
      program_ansi_header = true,
      program_nonansi_header = true,
      bind_directive = true,
      dpi_import_export = true,
      dpi_function_proto = true,
      dpi_task_proto = true,
      extern_tf_declaration = true,
    },
    query = [[
      (include_compiler_directive (quoted_string (quoted_string_item) @path)) @import
      (include_compiler_directive (system_lib_string) @path) @import
      (package_import_declaration (package_import_item) @path) @import

      (text_macro_definition (text_macro_name (simple_identifier) @name)) @definition.macro

      (package_declaration name: (simple_identifier) @name) @definition.module
      (module_declaration (module_ansi_header name: (simple_identifier) @name)) @definition.module
      (module_declaration (module_nonansi_header name: (simple_identifier) @name)) @definition.module
      (program_declaration (program_ansi_header name: (simple_identifier) @name)) @definition.module
      (program_declaration (program_nonansi_header name: (simple_identifier) @name)) @definition.module

      (interface_declaration (interface_ansi_header name: (simple_identifier) @name)) @definition.trait
      (interface_declaration (interface_nonansi_header name: (simple_identifier) @name)) @definition.trait
      (interface_class_declaration name: (simple_identifier) @name) @definition.trait
      (modport_declaration (modport_item (simple_identifier) @name)) @definition.field
      (clocking_declaration name: (simple_identifier) @name) @definition.field

      (class_declaration name: (simple_identifier) @name (class_type) @context.short) @definition.class
      (class_declaration name: (simple_identifier) @name) @definition.class
      (class_item (class_method (function_declaration (function_body_declaration name: (simple_identifier) @name)))) @definition.method
      (class_item (class_method (task_declaration (task_body_declaration name: (simple_identifier) @name)))) @definition.method
      ((class_item (class_method (class_constructor_declaration))) @definition.method (#set! prefix "new"))
      ((class_item (class_method (class_constructor_prototype))) @definition.method (#set! prefix "new"))
      (class_item (class_method (function_prototype name: (simple_identifier) @name))) @definition.method
      (class_item (class_method (task_prototype name: (simple_identifier) @name))) @definition.method
      (class_item (class_property (data_declaration (type_declaration type_name: (simple_identifier) @name)))) @definition.type
      (class_item (class_property (data_declaration (list_of_variable_decl_assignments (variable_decl_assignment name: (simple_identifier) @name))))) @definition.field
      (class_item (constraint_declaration (simple_identifier) @name)) @definition.field
      (class_item (covergroup_declaration name: (simple_identifier) @name)) @definition.field

      (type_declaration type_name: (simple_identifier) @name) @definition.type
      (type_parameter_declaration (list_of_type_assignments (type_assignment (simple_identifier) @name))) @definition.type
      (local_parameter_declaration (type_parameter_declaration (list_of_type_assignments (type_assignment (simple_identifier) @name)))) @definition.type
      (parameter_declaration (type_parameter_declaration (list_of_type_assignments (type_assignment (simple_identifier) @name)))) @definition.type
      (covergroup_declaration name: (simple_identifier) @name) @definition.type

      (local_parameter_declaration (list_of_param_assignments (param_assignment (simple_identifier) @name))) @definition.constant
      (parameter_declaration (list_of_param_assignments (param_assignment (simple_identifier) @name))) @definition.constant
      (parameter_port_list (list_of_param_assignments (param_assignment (simple_identifier) @name))) @definition.constant
      (parameter_port_declaration (list_of_param_assignments (param_assignment (simple_identifier) @name))) @definition.constant

      (module_instantiation instance_type: (simple_identifier) @context (hierarchical_instance (name_of_instance (simple_identifier) @name))) @definition.impl

      ((class_constructor_declaration (class_scope) @context) @definition.function (#set! suffix "new"))
      (function_declaration (function_body_declaration (class_scope) @context name: (simple_identifier) @name)) @definition.function
      (function_declaration (function_body_declaration name: (simple_identifier) @name)) @definition.function
      (task_declaration (task_body_declaration (class_scope) @context name: (simple_identifier) @name)) @definition.function
      (task_declaration (task_body_declaration name: (simple_identifier) @name)) @definition.function
      (function_prototype name: (simple_identifier) @name) @definition.function
      (task_prototype name: (simple_identifier) @name) @definition.function
      (property_declaration name: (simple_identifier) @name) @definition.function
      (sequence_declaration name: (simple_identifier) @name) @definition.function
    ]],
  }
end
