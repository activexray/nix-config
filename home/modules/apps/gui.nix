# nixGL-wrapped GUI applications and non-wrapped GUI apps
{
  pkgs,
  config,
  lib,
  ...
}: {
  home.packages = with pkgs;
    map config.lib.nixGL.wrap ([
        slack
        qucs-s
        prusa-slicer
        veracrypt
        signal-desktop
        ghidra
      ]
      # Games are built from source; skip them on the work machine (krocky).
      ++ lib.optionals (!config.targets.genericLinux.enable) [
        cockatrice
        unnamed-sdvx-clone
      ]
      # nixpkgs zoom-us segfaults on non-NixOS ("Could not initialize GLX"
      # even under nixGL); krocky uses the Flatpak (us.zoom.Zoom) instead.
      ++ lib.optional (!config.targets.genericLinux.enable) zoom-us);

  # Apps with home-manager modules. OnlyOffice and Obsidian keep writing their
  # own settings, so only the packages are managed.
  programs.onlyoffice = {
    enable = true;
    package = config.lib.nixGL.wrap pkgs.onlyoffice-desktopeditors;
  };
  programs.obsidian = {
    enable = true;
    package = config.lib.nixGL.wrap pkgs.obsidian;
  };
  services.remmina = {
    enable = true;
    package = config.lib.nixGL.wrap pkgs.remmina;
    systemdService.enable = false; # Don't start at login
    addRdpMimeTypeAssoc = !config.targets.genericLinux.enable; # See xdg.mime in krocky.nix
  };

  # Zoom link handler for the Flatpak on non-NixOS. Firefox (nixpkgs + nixGL)
  # exports LD_LIBRARY_PATH with Nix libs; inherited by /usr/bin/flatpak it
  # fails to load (GLIBC_2.38 not found) and zoommtg:// links do nothing.
  xdg.desktopEntries = lib.mkIf config.targets.genericLinux.enable {
    zoom-flatpak-handler = {
      name = "Zoom (link handler)";
      exec = "/usr/bin/env -u LD_LIBRARY_PATH /usr/bin/flatpak run --branch=stable --arch=x86_64 --command=zoom --file-forwarding us.zoom.Zoom @@u %U @@";
      noDisplay = true;
      mimeType = [
        "x-scheme-handler/zoommtg"
        "x-scheme-handler/zoomus"
        "x-scheme-handler/zoomphonecall"
      ];
    };
  };
}
