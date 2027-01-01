package("basepatch")
    set_kind("library", {headeronly = true})
    add_versions("1.0.0", "5f3ae4a86782c4a7a998cd1f7b46d9f9d4360b9b24954b4ac5805047ea271d13")
    add_patches("<=1.2.0", "patches/fix.patch", "5f3ae4a86782c4a7a998cd1f7b46d9f9d4360b9b24954b4ac5805047ea271d13")
