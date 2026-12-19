# Filter build-tree copies only. Flutter regenerates both inputs on pub get.
foreach(name IN ITEMS generated_plugins.cmake generated_plugin_registrant.cc)
  set(input "${FLUTTER_MANAGED_DIR}/${name}")
  set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS "${input}")
  file(READ "${input}" contents)
  # The include, registrar declaration, lookup and call each name the plugin.
  string(REGEX REPLACE "[^\n]*(flutter_inappwebview_linux|FlutterInappwebviewLinuxPlugin)[^\n]*\n" "" contents "${contents}")
  file(WRITE "${CMAKE_CURRENT_BINARY_DIR}/${name}" "${contents}")
endforeach()
