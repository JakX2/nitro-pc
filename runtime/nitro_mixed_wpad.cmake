# Patch the pinned WPAD source at verified anchors; never change upstream files.
function(nitro_patch_mixed_wpad source output)
  set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS "${source}")
  file(READ "${source}" body)
  string(REPLACE "\r\n" "\n" body "${body}")
  macro(replace_one old new)
    string(FIND "${body}" "${old}" at)
    if(at LESS 0)
      message(FATAL_ERROR "Nitro mixed WPAD: missing expected source anchor")
    endif()
    string(REPLACE "${old}" "" remaining "${body}")
    string(LENGTH "${body}" total)
    string(LENGTH "${remaining}" rest)
    string(LENGTH "${old}" expected)
    math(EXPR removed "${total}-${rest}")
    if(NOT removed EQUAL expected)
      message(FATAL_ERROR "Nitro mixed WPAD: nonunique source anchor")
    endif()
    string(REPLACE "${old}" "${new}" body "${body}")
  endmacro()
  replace_one([=[uint32_t device(uint32_t chan) {
    return classic_game ? WPAD_DEV_CLASSIC : nunchuk_game && chan == 0 ? WPAD_DEV_FREESTYLE : WPAD_DEV_CORE;
}]=] [=[bool mixed_game = false;
bool classic_channel(uint32_t chan) {
    return classic_game || (mixed_game && chan > 0 && chan < 4);
}
uint32_t device(uint32_t chan) {
    return classic_channel(chan) ? WPAD_DEV_CLASSIC : nunchuk_game && chan == 0 ? WPAD_DEV_FREESTYLE : WPAD_DEV_CORE;
}]=])
  replace_one("    if (!classic_game) return chan == 0;" "    if (!classic_channel(chan)) return chan == 0;")
  replace_one("    if (!classic_game && !nunchuk_game) {" "    if (!classic_game && !nunchuk_game && !mixed_game) {")
  # KPAD and WPAD have the same exact Remote-state expression (two occurrences).
  set(old "PadState p = chan == 0 && !classic_game ? video_pad() : PadState{};")
  string(REPLACE "${old}" "" remaining "${body}")
  string(LENGTH "${body}" total)
  string(LENGTH "${remaining}" rest)
  string(LENGTH "${old}" expected)
  math(EXPR removed "${total}-${rest}")
  math(EXPR twice "2*${expected}")
  if(NOT removed EQUAL twice)
    message(FATAL_ERROR "Nitro mixed WPAD: unexpected Remote sample anchors")
  endif()
  string(REPLACE "${old}" "PadState p = chan == 0 && !classic_channel(chan) ? video_pad() : PadState{};" body "${body}")
  replace_one("    if (classic_game) {                               // ex_status.cl" "    if (dev == WPAD_DEV_CLASSIC) {                     // ex_status.cl")
  replace_one("    if (chan == 0 && !classic_game) st16" "    if (chan == 0 && !classic_channel(chan)) st16")
  replace_one("void wpad_set_nunchuk(bool on) { nunchuk_game = on; }"
              "void wpad_set_nunchuk(bool on) { nunchuk_game = on; }\nvoid nitro_wpad_set_mixed(bool on) { mixed_game = on; }")
  file(CONFIGURE OUTPUT "${output}" CONTENT "${body}" @ONLY)
endfunction()
