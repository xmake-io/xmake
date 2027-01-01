add_rules("mode.debug", "mode.release")

target("test")
    set_kind("binary")
    set_plat("bare")
    set_toolchains("nasm", "gcc")
    add_files("src/main.c", "src/test.asm")
    add_ldflags("-nostdlib", "-no-pie", {force = true})
