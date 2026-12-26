set_policy("network.mode", "private")
set_policy("build.c++.msvc.runtime", "MD")

package("hostlibrary")
    on_load(function (package)
        package:data_set("loaded_runtime", package:config("runtimes"))
    end)
package_end()
