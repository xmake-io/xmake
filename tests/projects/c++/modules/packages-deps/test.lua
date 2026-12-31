inherit(".test_base")

function main(_)
    local clang_options = {compiler = "clang", version = clang_min_ver()}
    local gcc_options = {compiler = "gcc", version = gcc_min_ver()}
    local msvc_options = {version = msvc_min_ver()}
    if is_subhost("windows") then
        -- bar is an embedded source package, so its nested build installs foo again
        -- under bar's build cache; the resulting module scan path exceeds MAX_PATH
        -- and msvc cl.exe does not support long paths
        -- @see https://github.com/xmake-io/xmake/pull/7951
        msvc_options = nil
    end
    run_tests(clang_options, gcc_options, msvc_options)
end
