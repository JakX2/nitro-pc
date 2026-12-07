# Generate private translated callback substitutions; never publish game code.
# Both retail function fingerprints were independently emitted from the pinned
# original DOL and checked against the discovery unit boundaries.
function(nitro_startup_function _address _digest _old _new _old2 _new2)
    get_target_property(_sources recomp SOURCES)
    set(_match "")
    foreach(_source IN LISTS _sources)
        if(NOT _source MATCHES "^recomp_[0-9]+[.]cpp$")
            continue()
        endif()
        set(_path "${CMAKE_CURRENT_SOURCE_DIR}/${_source}")
        file(READ "${_path}" _text)
        string(FIND "${_text}" "void f_${_address}(PPCContext& c) {" _start)
        if(NOT _start EQUAL -1)
            set(_match "${_source}")
            break()
        endif()
    endforeach()
    if(NOT _match)
        message(FATAL_ERROR "Nitro startup: missing translated callback ${_address}")
    endif()
    set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS "${_path}")
    string(REPLACE "\r\n" "\n" _text "${_text}")
    string(FIND "${_text}" "void f_${_address}(PPCContext& c) {" _start)
    string(SUBSTRING "${_text}" ${_start} -1 _tail)
    string(FIND "${_tail}" "\n}\n" _end)
    if(_end LESS 0)
        message(FATAL_ERROR "Nitro startup: missing callback boundary")
    endif()
    math(EXPR _length "${_end}+2")
    string(SUBSTRING "${_tail}" 0 ${_length} _fn)
    string(SHA256 _sha "${_fn}")
    if(NOT _sha STREQUAL _digest)
        message(FATAL_ERROR "Nitro startup: callback ${_address} identity mismatch (${_sha})")
    endif()
    string(REPLACE "${_old}" "${_new}" _patched "${_fn}")
    if(_patched STREQUAL _fn)
        message(FATAL_ERROR "Nitro startup: missing callback anchor ${_address}")
    endif()
    if(NOT _old2 STREQUAL "")
        string(REPLACE "${_old2}" "${_new2}" _second "${_patched}")
        if(_second STREQUAL _patched)
            message(FATAL_ERROR "Nitro startup: missing second anchor ${_address}")
        endif()
        set(_patched "${_second}")
    endif()
    string(REPLACE "${_fn}" "${_patched}" _text "${_text}")
    string(PREPEND _text "#include \"nitro_pc_startup.h\"\n")
    set(_out "${CMAKE_CURRENT_BINARY_DIR}/nitro-startup-${_address}.cpp")
    file(CONFIGURE OUTPUT "${_out}" CONTENT "${_text}" @ONLY)
    list(REMOVE_ITEM _sources "${_match}")
    list(APPEND _sources "${_out}")
    set_property(TARGET recomp PROPERTY SOURCES "${_sources}")
    set_source_files_properties("${_out}" PROPERTIES INCLUDE_DIRECTORIES "${CMAKE_CURRENT_SOURCE_DIR};${CMAKE_CURRENT_LIST_DIR}")
    message(STATUS "Nitro startup: verified callback ${_address}")
endfunction()

# Early retrace: state 0 still registers sampling; skip the timed holds only.
# Keep the original internal fade value and black-frame counter, but submit
# a black warning draw. The state 4 readiness gate and unregister remain.
nitro_startup_function("8029F150" "c998c5f9d8563b136742ffa62f1cfb0cacc1577aab95241bf799e0eeea287a0a"
[=[    c.r[6] = ld32((c.r[13] + 0xFFFFD734u));]=]
[=[    c.r[6] = ld32((c.r[13] + 0xFFFFD734u));
    if (nitro_pc_startup::enabled() && (c.r[6] == 1u || c.r[6] == 2u)) {
        c.r[6] = nitro_pc_startup::state(c.r[6], true);
        st32((c.r[13] + 0xFFFFD734u), c.r[6]);
    }]=]
[=[    c.r[5] = rotl32(c.r[30], 0) & 0xFFu;]=]
[=[    c.r[5] = nitro_pc_startup::warning_alpha(rotl32(c.r[30], 0) & 0xFFu, nitro_pc_startup::enabled());]=])

# Frontend notification path: retain original 1s prompt timer and all
# resource callbacks. Shorten only the 15s auto-dismiss timer after the
# asynchronous NFS09_LOGO texture callback has set the readiness byte.
nitro_startup_function("801940C0" "57965eae56dc05f06f541819386a6d9ee69abe812617a85f235f59874af41dc3"
[=[    { uint32_t ea = (c.r[2] + 0xFFFF90ECu); { double v = (double)as_f32(ld32(ea)); c.f[0] = v; c.ps1[0] = v; } }]=]
[=[    { uint32_t ea = (c.r[2] + 0xFFFF90ECu); { double v = nitro_pc_startup::frontend_timeout((double)as_f32(ld32(ea)), nitro_pc_startup::enabled(), ld8(c.r[13] + 0xFFFFD069u) != 0); c.f[0] = v; c.ps1[0] = v; } }]=]
"" "")
