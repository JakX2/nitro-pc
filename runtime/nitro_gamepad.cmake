# Preserve queue diagnostics and any other private video replacement; inject only
# the opt-in SDL-to-Classic profile, never change the normal upstream mapping.
get_target_property(_pad_sources wiikit_hw SOURCES)
set(_pad_video "${NITRO_RUNTIME_PATCH_DIR}/video.cpp")
if(NOT _pad_video IN_LIST _pad_sources)
  set(_pad_video "${WIIKIT_RUNTIME}/video.cpp")
endif()
if(NOT _pad_video IN_LIST _pad_sources)
  message(FATAL_ERROR "Nitro: video source not found for controller bridge")
endif()
set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS "${_pad_video}")
file(READ "${_pad_video}" _pad_text)
set(_pad_anchor "ClassicState classic_from_pad(SDL_Gamepad* g) {")
string(FIND "${_pad_text}" "${_pad_anchor}" _pad_pos)
if(_pad_pos EQUAL -1 OR _pad_text MATCHES "nitro_pc_gamepad::sample")
  message(FATAL_ERROR "Nitro: unexpected gamepad input anchor")
endif()
string(REPLACE "${_pad_anchor}" [=[ClassicState classic_from_pad(SDL_Gamepad* g, int chan) {
    static const char* pc_pad = std::getenv("NITRO_PC_GAMEPAD");
    if (pc_pad && !std::strcmp(pc_pad,"1")) return nitro_pc_gamepad::sample(g,dead_zone,nitro_pad_bindings::for_channel(chan));]=] _pad_text "${_pad_text}")
# Pass the guest channel at the sole sampling call site.
set(_channel_anchor "classic_from_pad(chan_pad[i])")
string(FIND "${_pad_text}" "${_channel_anchor}" _channel_pos)
if(_channel_pos EQUAL -1)
  message(FATAL_ERROR "Nitro: missing per-channel gamepad sampling anchor")
endif()
string(REPLACE "${_channel_anchor}" "classic_from_pad(chan_pad[i],i)" _pad_text "${_pad_text}")
# A newly assigned physical controller must not inherit the previous
# occupant's motor request. Reset only this slot, never other players.
set(_rumble_add "    chan_pad[chan] = g;")
set(_rumble_remove "            SDL_CloseGamepad(chan_pad[i]);")
foreach(_anchor IN ITEMS _rumble_add _rumble_remove)
  string(FIND "${_pad_text}" "${${_anchor}}" _rumble_at)
  if(_rumble_at LESS 0)
    message(FATAL_ERROR "Nitro: missing controller lifecycle anchor")
  endif()
endforeach()
string(REPLACE "${_rumble_add}" "    rumble_want[chan] = false;\n${_rumble_add}" _pad_text "${_pad_text}")
string(REPLACE "${_rumble_remove}" "            rumble_want[i] = false;\n            SDL_RumbleGamepad(chan_pad[i], 0, 0, 0);\n${_rumble_remove}" _pad_text "${_pad_text}")
# Reuse Undercover's post-merge HOME filter. Existing owner key files are
# not rewritten; even a stale HOME assignment or SDL Guide is suppressed.
set(_home_anchor [=[    update_rumble();
    std::lock_guard<std::mutex> lk(pad_mx);]=])
string(FIND "${_pad_text}" "${_home_anchor}" _home_pos)
if(_home_pos EQUAL -1)
  message(FATAL_ERROR "Nitro: unexpected HOME filter input anchor")
endif()
string(REPLACE "${_home_anchor}" [=[    static const char* home = std::getenv("NITRO_WII_HOME_MENU");
    nitro_pc_home::filter(p, c, home && !std::strcmp(home,"1"));
    update_rumble();
    std::lock_guard<std::mutex> lk(pad_mx);]=] _pad_text "${_pad_text}")
# New default key files do not bind H to HOME.
string(REPLACE [=["Home  = H\n"]=] [=["Home  =\n"]=] _pad_text "${_pad_text}")
string(PREPEND _pad_text "#include \"nitro_pc_gamepad.h\"\n#include \"nitro_pc_home.h\"\n")
set(_pad_out "${CMAKE_CURRENT_BINARY_DIR}/nitro-pc-video.cpp")
file(CONFIGURE OUTPUT "${_pad_out}" CONTENT "${_pad_text}" @ONLY)
list(REMOVE_ITEM _pad_sources "${_pad_video}")
list(APPEND _pad_sources "${_pad_out}")
set_property(TARGET wiikit_hw PROPERTY SOURCES "${_pad_sources}")
