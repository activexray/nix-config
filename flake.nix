{
  description = "Kira's NixOS Config";

  # Sources for all nix flakes that make up the config
  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";

    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };

    # Home Manager
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Hardware Definitions
    hardware.url = "github:NixOS/nixos-hardware";

    # NixGL
    nixgl = {
      # nix-community/nixGL#226 (aggregate of open PRs); #227 is patched in below
      url = "github:catouc/nixGL";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Determinate Nix
    determinate.url = "https://flakehub.com/f/DeterminateSystems/determinate/*";

    # Doom Emacs
    nix-doom = {
      url = "github:marienz/nix-doom-emacs-unstraightened";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Nix User Repository
    nur = {
      url = "github:nix-community/NUR";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        flake-parts.follows = "flake-parts";
      };
    };

    # Catppuccin Everything
    catppuccin.url = "github:catppuccin/nix";

    # Unfucked Discord
    nixcord = {
      url = "github:FlameFlag/nixcord";
      inputs = {
        nixpkgs.follows = "nixpkgs";
      };
    };

    # Autoslop
    llm-agents = {
      url = "github:numtide/llm-agents.nix";
    };

    # AirPods control app (Rust rewrite; old Qt app still packaged in
    # nixpkgs as 0.2.5, which has flaky Qt SDP connections that make
    # AirPods drop the ACL link)
    librepods = {
      # linux/rust branch @ commit we tested; bump along with the branch
      url = "github:librepods-org/librepods/672e65ad36eebf21ff1c1a508066f9197ee56d17";
    };

    # llama.cpp (Qwen4 support needs newer than nixpkgs' release)
    llama-cpp = {
      url = "github:ggml-org/llama.cpp/b13083";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        flake-parts.follows = "flake-parts";
      };
    };

    # ADHD output-style skill for Claude Code / OpenCode
    i-have-adhd = {
      url = "github:ayghri/i-have-adhd";
      flake = false;
    };

    # negpy
    negpy = {
      # Fork until fix/rendercanvas-flit-core is merged upstream.
      url = "github:activexray/NegPy/fix/rendercanvas-flit-core";
      inputs = {
        nixpkgs.follows = "nixpkgs";
      };
    };
  };

  outputs = {
    self,
    nixpkgs,
    home-manager,
    hardware,
    nixgl,
    determinate,
    nix-doom,
    nur,
    catppuccin,
    nixcord,
    llm-agents,
    negpy,
    ...
  } @ inputs: let
    inherit (self) outputs;

    homeModules = [
      nix-doom.homeModule
      catppuccin.homeModules.catppuccin
      nixcord.homeModules.nixcord
    ];

    nixosModules = [
      determinate.nixosModules.default
      catppuccin.nixosModules.catppuccin
    ];

    # nixGL with nix-community/nixGL#227 (pcregrep -> pcre2grep; nixpkgs
    # removed pcre) applied. nixgl.packages can't be patched in place, so
    # rebuild it the same way nixGL's flake.nix does.
    nixgl' = let
      pkgs = nixpkgs.legacyPackages.x86_64-linux;
      src = pkgs.applyPatches {
        name = "nixGL-patched";
        src = nixgl;
        patches = [
          (pkgs.fetchpatch {
            url = "https://github.com/happy-dude/nixGL/commit/320297bd99179701d63e3670e64e636d6165afe2.patch";
            hash = "sha256-WXuqzULt5sXe0LKgYYP7Vqbu87BHlKQfFthl/29/MlA=";
          })
        ];
      };
      gl = import "${src}/default.nix" {
        inherit pkgs;
        enable32bits = true;
        enableIntelX86Extensions = true;
      };
    in
      nixgl
      // {
        packages.x86_64-linux = rec {
          default = nixGLDefault;
          nixGLDefault = gl.auto.nixGLDefault;
          nixGLNvidia = gl.auto.nixGLNvidia;
          nixGLNvidiaBumblebee = gl.auto.nixGLNvidiaBumblebee;
          nixGLIntel = gl.nixGLIntel;
          nixVulkanNvidia = gl.auto.nixVulkanNvidia;
          nixVulkanIntel = gl.nixVulkanIntel;
        };
      };

    overlays = [
      nur.overlays.default
      (import ./overlays/cockatrice.nix)
      (import ./overlays/neocmakelsp.nix)
      (import ./overlays/unnamed-sdvx-clone.nix)
      (import ./overlays/gnustep-base.nix)
      (import ./overlays/rendercanvas.nix)
      (import ./overlays/prusa-slicer.nix)
      llm-agents.overlays.shared-nixpkgs
      # Replace nixpkgs' librepods (Qt 0.2.5) with the Rust rewrite so the
      # nixos librepods module (systemPackages + cap_net_admin wrapper)
      # picks up the new binary
      (final: prev: {
        librepods = inputs.librepods.packages.${final.stdenv.hostPlatform.system}.default.overrideAttrs (old: {
          # security.wrappers requires an ELF at bin/librepods, but the
          # flake installs a shell script that exports LD_LIBRARY_PATH
          # and execs bin/.librepods-wrapped (needed for dlopen'd vulkan/
          # wayland/bluez libs the rpath doesn't cover). Fold the script's
          # library paths into the ELF's rpath and install the ELF as
          # bin/librepods so it works without the env vars.
          postFixup =
            (old.postFixup or "")
            + ''
              rpath="$(grep -oE "/nix/store/[a-z0-9]+-[^\':]+/lib" "$out/bin/librepods" | sort -u | tr '\n' ':')"
              mv "$out/bin/.librepods-wrapped" "$out/bin/librepods"
              ${final.patchelf}/bin/patchelf --set-rpath "$(${final.patchelf}/bin/patchelf --print-rpath "$out/bin/librepods"):$rpath" "$out/bin/librepods"
            '';
        });
      })
    ];

    # A function to automatically set the hostname and hostname-derived config
    commonModules = name:
      [
        ./nixos/common
        {networking.hostName = name;}
        {nixpkgs.overlays = overlays;}
        {
          home-manager = {
            # Just pass the whole input output sets to HM
            extraSpecialArgs = {
              inherit inputs outputs;
              nixgl = nixgl';
            };
            useUserPackages = true;
            useGlobalPkgs = true;
            backupFileExtension = "backup";
            sharedModules = homeModules;
            users = {
              kiran = import ./home/${name}.nix;
            };
          };
        }
        ./nixos/${name}
      ]
      ++ nixosModules;

    # A function to create the NixOS systems
    mkSystem = name: cfg:
      nixpkgs.lib.nixosSystem {
        system = cfg.system or "x86_64-linux";
        modules = (commonModules name) ++ (cfg.modules or []);
        specialArgs = {inherit inputs outputs;};
      };

    # The systems we'll configure
    systems = {
      # My home desktop
      kix = {};
      # My framework laptop
      kixtop = {};
    };
  in {
    # Build the systems for NixOS
    nixosConfigurations = nixpkgs.lib.mapAttrs mkSystem systems;

    # Provide the home configuration for non-nixOS work machine
    homeConfigurations."kshila" = home-manager.lib.homeManagerConfiguration {
      pkgs = import nixpkgs {
        system = "x86_64-linux";
        config = {
          allowUnfree = true;
          # onlyoffice-desktopeditors still needs gtk2 (nixpkgs#410814)
          problems.handlers."gtk+".broken = "warn";
        };
        overlays = overlays;
      };

      # The home-config for the standalone install
      modules =
        [
          ./home/krocky.nix
        ]
        ++ homeModules;

      # Passing along nixgl to the standalone
      extraSpecialArgs = {
        inherit inputs;
        nixgl = nixgl';
      };
    };

    # Exported packages: custom derivations and nixGL-wrapped apps
    packages.x86_64-linux = let
      pkgs = import nixpkgs {
        system = "x86_64-linux";
        config.allowUnfree = true;
        overlays = overlays;
      };
      nixGLWrap = pkg:
        pkgs.runCommand "${pkg.name}-nixgl-wrapped" {
          nativeBuildInputs = [pkgs.makeWrapper];
        } ''
          mkdir -p $out/bin
          for bin in ${pkg}/bin/*; do
            makeWrapper "${nixgl'.packages.x86_64-linux.nixGLDefault}/bin/nixGL" \
              "$out/bin/$(basename $bin)" \
              --add-flags "$bin"
          done
        '';
    in {
      # flake outputs so we can nix run .#whatever
      # kicad = nixGLWrap (pkgs.kicad-small.override {compressStep = false;});
      # negpy = nixGLWrap pkgs.negpy;
    };

    # `nix fmt` formatter (also used by the claude-code PostToolUse hook)
    formatter.x86_64-linux = nixpkgs.legacyPackages.x86_64-linux.alejandra;
  };
}
