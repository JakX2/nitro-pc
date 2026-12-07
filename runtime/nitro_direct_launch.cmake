# Only the Windows executable gets no-argument direct launch.
# Explicit developer CLI invocations continue through the original main.
if(WIN32)
  set(_boot_original "${WIIKIT_RUNTIME}/wiiboot.cpp")
  get_target_property(_boot_sources wiiboot SOURCES)
  if(NOT _boot_original IN_LIST _boot_sources)
    message(FATAL_ERROR "Nitro: original wiiboot entry source missing")
  endif()
  set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS "${_boot_original}")
  file(READ "${_boot_original}" _boot)
  string(REPLACE "\r\n" "\n" _boot "${_boot}")
  set(_anchor "int main(int argc, char** argv) {")
  string(FIND "${_boot}" "${_anchor}" _at)
  string(REPLACE "${_anchor}" "" _without "${_boot}")
  string(LENGTH "${_boot}" _length)
  string(LENGTH "${_without}" _remaining)
  string(LENGTH "${_anchor}" _expected)
  math(EXPR _removed "${_length}-${_remaining}")
  if(_at LESS 0 OR NOT _removed EQUAL _expected)
    message(FATAL_ERROR "Nitro: unexpected wiiboot entry anchor")
  endif()
  string(REPLACE "${_anchor}" "${_anchor}\n    if (argc == 1) return nitro_direct::launch();" _boot "${_boot}")
  string(PREPEND _boot "#include \"nitro_direct_launch.h\"\n")
  set(_boot_out "${CMAKE_CURRENT_BINARY_DIR}/nitro-direct-boot.cpp")
  file(CONFIGURE OUTPUT "${_boot_out}" CONTENT "${_boot}" @ONLY)
  list(REMOVE_ITEM _boot_sources "${_boot_original}")
  list(APPEND _boot_sources "${_boot_out}" "${CMAKE_CURRENT_LIST_DIR}/nitro_direct_launch.cpp")
  set_property(TARGET wiiboot PROPERTY SOURCES "${_boot_sources}")
  target_include_directories(wiiboot PRIVATE "${CMAKE_CURRENT_LIST_DIR}")
  target_link_libraries(wiiboot user32)
  # Refresh the helper scripts even on an incremental, no-relink build.
  # TARGET_FILE_DIR cannot be used in a dependency target without care:
  # copying after wiiboot via POST_BUILD plus configure-time copy avoids
  # a dependency cycle. The output directory is known for the Ninja
  # owner build; POST_BUILD also covers multi-config generators.
  add_custom_command(TARGET wiiboot POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_directory
      "${CMAKE_CURRENT_LIST_DIR}/../launcher" "$<TARGET_FILE_DIR:wiiboot>/launcher"
    VERBATIM)
  file(COPY "${CMAKE_CURRENT_LIST_DIR}/../launcher" DESTINATION "${CMAKE_CURRENT_BINARY_DIR}")
  if(TARGET SDL3::SDL3-shared)
    add_custom_command(TARGET wiiboot POST_BUILD
      COMMAND "${CMAKE_COMMAND}" -E copy_if_different
        "$<TARGET_FILE:SDL3::SDL3-shared>" "$<TARGET_FILE_DIR:wiiboot>"
      VERBATIM)
  endif()
endif()
