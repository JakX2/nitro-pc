# Reset a stale AX wait deadline only on AI DMA enable/disable transitions.
# Works on both the pinned original and the existing CP-first private source.
function(nitro_patch_ai_restart source output)
  set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS "${source}")
  file(READ "${source}" _hw)
  string(REPLACE "\r\n" "\n" _hw "${_hw}")
  set(_old [=[void ai_dma_write(uint16_t v) {
    bool on = v & 0x8000;
    if (on && !ai_dma_on) {
        store_write(0xCC005036, v, 2);
        ai_dma_block();
        ai_dma_next = HostClock::now() + ai_dma_period;
    }
    ai_dma_on = on;
}]=])
  set(_new [=[void ai_dma_write(uint16_t v) {
    bool on = v & 0x8000;
    // A previous DMA session may have stopped while waiting for AX.
    // The new session must not inherit its expired patience deadline.
    if (on != ai_dma_on) ai_wait_from = HostClock::time_point{};
    if (on && !ai_dma_on) {
        store_write(0xCC005036, v, 2);
        ai_dma_block();
        ai_dma_next = HostClock::now() + ai_dma_period;
    }
    ai_dma_on = on;
}]=])
  string(FIND "${_hw}" "${_old}" _at)
  if(_at LESS 0)
    message(FATAL_ERROR "Nitro: unexpected AI DMA restart body")
  endif()
  string(REPLACE "${_old}" "" _remainder "${_hw}")
  string(LENGTH "${_hw}" _total)
  string(LENGTH "${_remainder}" _remaining)
  string(LENGTH "${_old}" _expected)
  math(EXPR _removed "${_total}-${_remaining}")
  if(NOT _removed EQUAL _expected)
    message(FATAL_ERROR "Nitro: non-unique AI DMA restart body")
  endif()
  string(REPLACE "${_old}" "${_new}" _hw "${_hw}")
  file(CONFIGURE OUTPUT "${output}" CONTENT "${_hw}" @ONLY)
endfunction()
