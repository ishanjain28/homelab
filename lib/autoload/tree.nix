lib: {
  directories =
    dir:
    if builtins.pathExists dir then
      builtins.attrNames (lib.filterAttrs (_name: type: type == "directory") (builtins.readDir dir))
    else
      [ ];

  defaultNixFiles =
    dir:
    lib.sortOn (file: toString (dirOf file)) (
      builtins.filter (file: baseNameOf file == "default.nix") (lib.filesystem.listFilesRecursive dir)
    );
}
