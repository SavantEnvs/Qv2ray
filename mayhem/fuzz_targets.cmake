# Injected into upstream's top-level project with -DCMAKE_PROJECT_qv2ray_INCLUDE=<this file> by
# mayhem/build.sh (no upstream file is edited). It runs right after `project(qv2ray)` and defers the
# definition of the fuzz targets to the end of the top-level CMakeLists.txt, once `qv2ray_baselib`
# (the static library holding the share-link parsers) exists. Inert unless MAYHEM_FUZZ is ON.
option(MAYHEM_FUZZ "Build the mayhem/ fuzz harnesses" OFF)
if(MAYHEM_FUZZ)
    set(MAYHEM_FUZZ_TARGETS fuzz_vmess fuzz_vmess_new fuzz_vless fuzz_ss fuzz_ssd fuzz_config_to_string)
    # fuzz_vmess_new parses one input per process: vmess_new::Deserialize keeps a function-local
    # `static` lambda that captures the first call's local QUrlQuery by reference, so every later call
    # in the same process reads a dead stack object (SEGV in QUrlQuery::hasQueryItem). A libFuzzer loop
    # therefore crashes on its second input whatever it is; a fresh process per input does not.
    set(MAYHEM_FILE_INPUT_TARGETS fuzz_vmess_new)
    function(mayhem_add_fuzzers)
        separate_arguments(_engine UNIX_COMMAND "${MAYHEM_LIB_FUZZING_ENGINE}")
        add_library(mayhem_standalone_main OBJECT "${MAYHEM_STANDALONE_MAIN}")
        add_library(mayhem_lsan_off OBJECT "${MAYHEM_LSAN_OFF}")
        foreach(t ${MAYHEM_FUZZ_TARGETS})
            add_executable(${t} "${CMAKE_SOURCE_DIR}/mayhem/harnesses/${t}.cpp" $<TARGET_OBJECTS:mayhem_lsan_off>)
            target_link_libraries(${t} PRIVATE qv2ray_baselib)
            target_include_directories(${t} PRIVATE "${CMAKE_SOURCE_DIR}/mayhem/harnesses")
            if(t IN_LIST MAYHEM_FILE_INPUT_TARGETS)
                # One input per process (see the harness): a main() reading one file, its own reproducer.
                continue()
            endif()
            target_compile_options(${t} PRIVATE ${_engine})
            target_link_options(${t} PRIVATE ${_engine})
            add_executable(${t}-standalone "${CMAKE_SOURCE_DIR}/mayhem/harnesses/${t}.cpp"
                $<TARGET_OBJECTS:mayhem_lsan_off> $<TARGET_OBJECTS:mayhem_standalone_main>)
            target_link_libraries(${t}-standalone PRIVATE qv2ray_baselib)
            target_include_directories(${t}-standalone PRIVATE "${CMAKE_SOURCE_DIR}/mayhem/harnesses")
        endforeach()
    endfunction()
    cmake_language(DEFER DIRECTORY "${CMAKE_SOURCE_DIR}" CALL mayhem_add_fuzzers)
endif()
