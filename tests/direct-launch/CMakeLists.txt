cmake_minimum_required(VERSION 3.16)
project(nitro_direct_launch_tests LANGUAGES CXX)
enable_testing()
add_executable(test_direct_launch test_direct_launch.cpp)
target_compile_features(test_direct_launch PRIVATE cxx_std_17)
target_include_directories(test_direct_launch PRIVATE ../../runtime)
if(WIN32)
  # Compile and link the actual Win32 bootstrap implementation, not a mock.
  target_sources(test_direct_launch PRIVATE ../../runtime/nitro_direct_launch.cpp)
  target_link_libraries(test_direct_launch PRIVATE user32)
  add_custom_command(TARGET test_direct_launch POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E make_directory "$<TARGET_FILE_DIR:test_direct_launch>/launcher"
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
      "${CMAKE_CURRENT_SOURCE_DIR}/fixture.ps1"
      "$<TARGET_FILE_DIR:test_direct_launch>/launcher/nitro_launcher.ps1"
    VERBATIM)
  add_test(NAME test_native_powershell_launch COMMAND test_direct_launch --invoke)
  set_tests_properties(test_native_powershell_launch PROPERTIES TIMEOUT 20)
endif()
if(MSVC)
  target_compile_options(test_direct_launch PRIVATE /UNDEBUG)
else()
  target_compile_options(test_direct_launch PRIVATE -UNDEBUG)
endif()
add_test(NAME test_direct_launch COMMAND test_direct_launch)
