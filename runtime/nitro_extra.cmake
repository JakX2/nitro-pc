# Include via generated WiiKit project's -DWIIKIT_EXTRA=/path/to/nitro_extra.cmake.
# Generate the replacement sources using the repository's digest-checked tools.
if(NOT TARGET wiikit_hw OR NOT TARGET wiiboot OR NOT DEFINED WIIKIT_RUNTIME)
  message(FATAL_ERROR "Nitro requires the generated WiiKit runtime targets")
endif()
set(NITRO_RUNTIME_PATCH_DIR "" CACHE PATH "Private directory with generated hw.cpp, disc.cpp and optional video.cpp and audio.cpp")
set(NITRO_GL_INCLUDE_DIR "" CACHE PATH "Optional directory providing real OpenGL headers")
if(NOT IS_DIRECTORY "${NITRO_RUNTIME_PATCH_DIR}")
  message(FATAL_ERROR "Set NITRO_RUNTIME_PATCH_DIR to generated runtime replacements")
endif()
include("${CMAKE_CURRENT_LIST_DIR}/nitro_ai_restart.cmake")
get_target_property(_nitro_sources wiikit_hw SOURCES)
foreach(_name IN ITEMS hw.cpp disc.cpp video.cpp audio.cpp)
  set(_patch "${NITRO_RUNTIME_PATCH_DIR}/${_name}")
  if(NOT EXISTS "${_patch}")
    if(_name STREQUAL "video.cpp" OR _name STREQUAL "audio.cpp")
      continue()
    endif()
    message(FATAL_ERROR "Missing Nitro runtime replacement: ${_patch}")
  endif()
  if(_name STREQUAL "hw.cpp")
    set(_hw_out "${CMAKE_CURRENT_BINARY_DIR}/nitro-ai-hw.cpp")
    nitro_patch_ai_restart("${_patch}" "${_hw_out}")
    set(_patch "${_hw_out}")
  endif()
  if(_name STREQUAL "disc.cpp")
    # Keep private generated replacements intact. Inject only two verified anchors.
    file(READ "${_patch}" _nitro_disc)
    set(_open_anchor "    std::sort(g_regions.begin(), g_regions.end(),")
    set(_read_anchor "        size_t got = std::fread(out + (a - off), 1, (size_t)(b - a), f);")
    string(FIND "${_nitro_disc}" "${_open_anchor}" _open_pos)
    string(FIND "${_nitro_disc}" "${_read_anchor}" _read_pos)
    if(_open_pos EQUAL -1 OR _read_pos EQUAL -1)
      message(FATAL_ERROR "Unexpected Nitro disc patch anchors")
    endif()
    string(PREPEND _nitro_disc "#include \"nitro_pc_text.h\"\n#include \"nitro_pc_global.h\"\n")
    string(REPLACE "${_open_anchor}" [=[    nitro_pc_text::bytes.clear();
    nitro_pc_text::source_path.clear();
    const auto art_mode = nitro_pc_art::mode();
    const char* pc = std::getenv("NITRO_PC_NUNCHUK");
    const char* profile = std::getenv("NITRO_PC_PROMPTS");
    if (pc && !std::strcmp(pc, "1") && profile && *profile &&
        (std::strcmp(profile,"custom") || art_mode=="custom")) {
        const std::string path = root + "/files/LANGUAGES/English_Global.bin";
        if (nitro_pc_text::prepare(path, slurp(path), profile))
            rt_log("nitro input: English keyboard prompts (%s)", profile);
        else rt_log("nitro input: English keyboard prompts unavailable; original retained");
    } else if (art_mode=="ps4" || art_mode=="xbox") {
        const std::string path = root + "/files/LANGUAGES/English_Global.bin";
        const nitro_pad_bindings::Map defaults;
        const auto& map=nitro_pc_art::custom_pad()?nitro_pad_bindings::active():defaults;
        if (nitro_pc_text::prepare(path,slurp(path),art_mode.c_str(),map))
            rt_log("nitro input: English controller title prompt (%s)",art_mode.c_str());
        else rt_log("nitro input: English controller title prompt unavailable; original retained");
    }
    nitro_pc_art::diagrams = {};
    nitro_pc_art::glyphs = {};
    nitro_pc_global::disc_overlay = {};
    nitro_pc_global::controls_overlay = {};
    if (!art_mode.empty()) {
        if (art_mode=="keyboard" || art_mode=="custom") {
            const std::string controls=root+"/files/FRONTEND/AptScreens/screens/MainMenu/M03b_Controls.const";
            if(nitro_pc_global::prepare_controls(controls,slurp(controls)))
                rt_log("nitro input: separate keyboard menu and accelerator icons");
            else rt_log("nitro input: Controls constant unavailable; shared accelerator icon retained");
        }
        const std::string library = root + "/files/FRONTEND/AptScreens/library/";
        const std::string diagram = library + "StateManager/StateManagerComponent.bin";
        const std::string glyph = library + "WiiText.bin";
        const bool diagram_ok = nitro_pc_art::prepare_diagrams(diagram, slurp(diagram), art_mode);
        bool glyph_ok = nitro_pc_art::prepare_glyphs(glyph, slurp(glyph), art_mode);
        nitro_pc_art::CustomArt custom;
        unsigned nav = 0;
        if (art_mode == "keyboard") nav = nitro_pc_global::wasd_profile() ? 3 : 2;
        else if (art_mode == "custom" && nitro_pc_art::custom_art(custom)) nav = custom.navigation;
        if (glyph_ok) glyph_ok = nitro_pc_global::patch_navigation(nitro_pc_art::glyphs.bytes,nav);
        const std::string global = root + "/files/GLOBAL/GLOBALB.BUN";
        if (nitro_pc_global::prepare_disc(global, slurp(global), art_mode))
            rt_log("nitro input: GLOBALB controls artwork (%s, disc)", art_mode.c_str());
        else if(nitro_pc_global::keyboard_menu_separated()) {
            nitro_pc_global::controls_overlay={};
            rt_log("nitro input: GLOBALB raw fingerprint unavailable; shared accelerator icon retained");
        }
        if (!diagram_ok || !glyph_ok) {
            nitro_pc_art::diagrams = {}; nitro_pc_art::glyphs = {};
            rt_log("nitro input: PC artwork unavailable; original retained");
        } else rt_log("nitro input: PC artwork (%s)", art_mode.c_str());
    }
    std::sort(g_regions.begin(), g_regions.end(),]=] _nitro_disc "${_nitro_disc}")
    string(REPLACE "${_read_anchor}" "${_read_anchor}\n        nitro_pc_text::overlay(it->path, a - it->off, out + (a - off), got);\n        nitro_pc_art::diagrams.read(it->path, a - it->off, out + (a - off), got);\n        nitro_pc_art::glyphs.read(it->path, a - it->off, out + (a - off), got);\n        nitro_pc_global::disc_overlay.read(it->path, a - it->off, out + (a - off), got);\n        nitro_pc_global::controls_overlay.read(it->path, a - it->off, out + (a - off), got);" _nitro_disc "${_nitro_disc}")
    set(_patch "${CMAKE_CURRENT_BINARY_DIR}/nitro-pc-disc.cpp")
    file(CONFIGURE OUTPUT "${_patch}" CONTENT "${_nitro_disc}" @ONLY)
  endif()
  set(_original "${WIIKIT_RUNTIME}/${_name}")
  if(NOT _original IN_LIST _nitro_sources)
    message(FATAL_ERROR "Unexpected WiiKit source list: ${_original}")
  endif()
  list(REMOVE_ITEM _nitro_sources "${_original}")
  list(APPEND _nitro_sources "${_patch}")
endforeach()
set_property(TARGET wiikit_hw PROPERTY SOURCES "${_nitro_sources}")
target_include_directories(wiikit_hw PRIVATE "${CMAKE_CURRENT_LIST_DIR}")
target_sources(wiiboot PRIVATE "${CMAKE_CURRENT_LIST_DIR}/nitro_layer.cpp")
target_include_directories(wiiboot PRIVATE "${WIIKIT_RUNTIME}")
if(NITRO_GL_INCLUDE_DIR)
  target_include_directories(wiikit_hw PRIVATE "${NITRO_GL_INCLUDE_DIR}")
endif()

# Optional owner-supplied icon. Do not redistribute original artwork in Git.
if(WIN32)
  set_target_properties(wiiboot PROPERTIES OUTPUT_NAME "nitro")
endif()
set(NITRO_WINDOWS_ICON "" CACHE FILEPATH "Local Windows .ico to embed in nitro.exe")
if(WIN32 AND NITRO_WINDOWS_ICON)
  get_filename_component(_nitro_icon "${NITRO_WINDOWS_ICON}" ABSOLUTE)
  if(NOT EXISTS "${_nitro_icon}" OR IS_DIRECTORY "${_nitro_icon}")
    message(FATAL_ERROR "NITRO_WINDOWS_ICON must name an existing .ico file")
  endif()
  enable_language(RC)
  set(_nitro_icon_copy "${CMAKE_CURRENT_BINARY_DIR}/nitro-app.ico")
  set(_nitro_rc "${CMAKE_CURRENT_BINARY_DIR}/nitro-app.rc")
  configure_file("${_nitro_icon}" "${_nitro_icon_copy}" COPYONLY)
  file(CONFIGURE OUTPUT "${_nitro_rc}" CONTENT "101 ICON \"${_nitro_icon_copy}\"\n" @ONLY)
  set_source_files_properties("${_nitro_rc}" PROPERTIES OBJECT_DEPENDS "${_nitro_icon_copy}")
  target_sources(wiiboot PRIVATE "${_nitro_rc}")
endif()

include("${CMAKE_CURRENT_LIST_DIR}/nitro_gesture.cmake")

include("${CMAKE_CURRENT_LIST_DIR}/nitro_gamepad.cmake")

include("${CMAKE_CURRENT_LIST_DIR}/nitro_startup.cmake")

include("${CMAKE_CURRENT_LIST_DIR}/nitro_global.cmake")

# Standalone controller capture helper for the launcher; build with wiiboot.
add_executable(nitro-pad-capture "${CMAKE_CURRENT_LIST_DIR}/nitro_pad_capture.cpp")
target_compile_features(nitro-pad-capture PRIVATE cxx_std_17)
target_link_libraries(nitro-pad-capture PRIVATE SDL3::SDL3)
add_dependencies(wiiboot nitro-pad-capture)

# Channel-specific extensions for the opt-in mixed keyboard/pad scheme.
include("${CMAKE_CURRENT_LIST_DIR}/nitro_mixed_wpad.cmake")
get_target_property(_mixed_sources wiikit_hw SOURCES)
set(_mixed_original "${WIIKIT_RUNTIME}/wpad.cpp")
if(NOT _mixed_original IN_LIST _mixed_sources)
  message(FATAL_ERROR "Nitro: original WPAD source unavailable")
endif()
set(_mixed_out "${CMAKE_CURRENT_BINARY_DIR}/nitro-mixed-wpad.cpp")
nitro_patch_mixed_wpad("${_mixed_original}" "${_mixed_out}")
list(REMOVE_ITEM _mixed_sources "${_mixed_original}")
list(APPEND _mixed_sources "${_mixed_out}")
set_property(TARGET wiikit_hw PROPERTY SOURCES "${_mixed_sources}")

include("${CMAKE_CURRENT_LIST_DIR}/nitro_direct_launch.cmake")
