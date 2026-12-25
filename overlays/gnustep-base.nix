# Clang 23 build fix, backported from NixOS/nixpkgs#607236 (merged 2026-12-25).
# Drop once nixos-unstable includes it.
final: prev: {
  gnustep-base = prev.gnustep-base.overrideAttrs (old: {
    patches =
      (old.patches or [])
      ++ [
        # https://github.com/gnustep/libs-base/issues/589
        (final.fetchpatch {
          url = "https://github.com/gnustep/libs-base/commit/bace6f54fd5fb882cb3adc79c87cc82d5c6d9c70.patch";
          hash = "sha256-+dYOpMulyB2A4O2yILrE0EhrerEmhmN1jY4xwgdxcYo=";
        })
        # https://github.com/gnustep/libs-base/issues/809
        (final.fetchpatch {
          url = "https://github.com/gnustep/libs-base/commit/4a61eee44f537e5f83f68d447c29a6e5b6e40fdc.patch";
          hash = "sha256-f3v4JxHnUnIoyfecXx4B051OKyWXLLpHrUZbP9N4WYI=";
        })
      ];
  });
}
