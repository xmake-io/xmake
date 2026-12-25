add_rules("mode.release")

-- a shared dependency chain: app -> shared_mid -> shared_dep
-- the consumer must be relinked when a shared dependency changes its exports,
-- otherwise the build passes and only the runtime loader reports the mismatch.
-- https://github.com/xmake-io/xmake/issues/7928

target("shared_dep")
    set_kind("shared")
    add_files("src/shared_dep.c")

target("shared_mid")
    set_kind("shared")
    add_deps("shared_dep")
    add_files("src/shared_mid.c")

target("app")
    set_kind("binary")
    add_deps("shared_mid")
    add_files("src/main.c")
