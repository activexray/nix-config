# CLI and utility packages
{pkgs, ...}: {
  home.packages = with pkgs; [
    # Very important
    cowsay
    lolcat

    # utils
    grc
    pciutils
    alejandra
    (aspellWithDicts (dicts: with dicts; [en]))
    unzip
    dosfstools
    mtools
    cachix
    usbutils
    iperf3
    nix-output-monitor

    # Wine
    wineWow64Packages.stable
    winetricks

    # nix tools
    any-nix-shell
    nil

    # documents
    pdf2svg
    poppler
    typst
    typstyle

    # build tools
    ninja
    cmake

    # science/data
    julia-bin
  ];

  # Tools with home-manager modules (helix and tmux get themed by catppuccin)
  programs = {
    ripgrep.enable = true;
    fd.enable = true;
    jq.enable = true;
    ruff.enable = true;
    helix.enable = true;
    # No settings here: htop saves its own htoprc from the UI
    htop.enable = true;
    # Also refreshes the tldr page cache on a timer
    tealdeer.enable = true;
    tmux = {
      enable = true;
      terminal = "tmux-256color";
      keyMode = "vi"; # What tmux picks by itself with EDITOR=vim
    };
    gh = {
      enable = true;
      # git talks to GitHub over ssh
      gitCredentialHelper.enable = false;
      settings = {
        git_protocol = "ssh";
        aliases.co = "pr checkout";
      };
    };
  };
}
