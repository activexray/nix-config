{config, ...}: {
  programs.nixcord = {
    enable = true;
    user = config.home.username;
    homeDirectory = config.home.homeDirectory;

    # Phoenix: Discord's native (Rust) client, no client mod
    discord.phoenix = {
      enable = true;
      installPackage = false; # Below, wraps nixGL
    };
  };

  # Wrap the final assembled package with nixGL
  home.packages = [
    (config.lib.nixGL.wrap config.programs.nixcord.finalPackage.phoenix)
  ];
}
