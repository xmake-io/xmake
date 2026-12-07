set_policy("network.mode", "private")

package("sdkprobe")
    add_links("sdkprobe")
    on_install(function (package)
        local source = path.join(package:scriptdir(), "library")
        os.cp(path.join(source, "xmake.lua"), ".")
        os.cp(path.join(source, "sdkprobe.c"), ".")
        import("package.tools.xmake").install(package, {})
    end)
package_end()

add_requires("sdkprobe", {system = false, build = true})

target("consumer")
    set_kind("binary")
    add_files("main.c")
    add_packages("sdkprobe")
