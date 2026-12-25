# Official WinSparkle SDK, pinned independently of the runner image.
set(WINSPARKLE_SDK "${CMAKE_BINARY_DIR}/WinSparkle-0.9.4")
if(NOT EXISTS "${WINSPARKLE_SDK}/include/winsparkle.h")
  file(DOWNLOAD
    "https://github.com/vslavik/winsparkle/releases/download/v0.9.4/WinSparkle-0.9.4.zip"
    "${CMAKE_BINARY_DIR}/winsparkle.zip"
    EXPECTED_HASH SHA256=6037df37fc263bd1650a1c4949681a9d40ffe991d01f35892a406cb5d103c976
    TLS_VERIFY ON)
  execute_process(COMMAND "${CMAKE_COMMAND}" -E tar xf "${CMAKE_BINARY_DIR}/winsparkle.zip"
    WORKING_DIRECTORY "${CMAKE_BINARY_DIR}" RESULT_VARIABLE unpack_result)
  if(NOT unpack_result EQUAL 0)
    message(FATAL_ERROR "Could not extract WinSparkle SDK")
  endif()
endif()
file(READ "${CMAKE_CURRENT_SOURCE_DIR}/../../tool/updates/windows-public-key.txt" PULSE_UPDATE_PUBLIC_KEY)
string(STRIP "${PULSE_UPDATE_PUBLIC_KEY}" PULSE_UPDATE_PUBLIC_KEY)
configure_file("update_config.h.in" "${CMAKE_CURRENT_BINARY_DIR}/update_config.h" @ONLY)
target_include_directories(${BINARY_NAME} PRIVATE "${WINSPARKLE_SDK}/include" "${CMAKE_CURRENT_BINARY_DIR}")
target_link_libraries(${BINARY_NAME} PRIVATE "${WINSPARKLE_SDK}/x64/Release/WinSparkle.lib")
set(WINSPARKLE_SDK "${WINSPARKLE_SDK}" PARENT_SCOPE)
