{
  pkgs,
  config,
  lib,
  inputs,
  ...
}: let
  adhd = "${inputs.i-have-adhd}";
  # i-have-adhd installed per its INSTALL.md (plugin + always-on flag) for
  # both Claude Code and OpenCode. The Claude SessionStart hook shells out to
  # bare `node`, which isn't on PATH here, so pin it to nixpkgs' node.
  adhdPlugin = pkgs.runCommand "i-have-adhd-plugin" {} ''
    cp -r ${adhd} $out
    chmod -R u+w $out
    substituteInPlace $out/hooks/hooks.json \
      --replace-fail '"command": "node ' '"command": "${lib.getExe pkgs.nodejs} '
  '';
in {
  programs.mcp = {
    enable = true;
    servers = {
      ghidra-bridge = {
        command = "${pkgs.uv}/bin/uv";
        args = ["run" "--directory" "${config.home.homeDirectory}/src/ghidra-mcp" "bridge-mcp-ghidra"];
      };
    };
  };

  programs.opencode = {
    enable = true;
    package = pkgs.llm-agents.opencode;
    enableMcpIntegration = true;
    # Version is pinned by the llm-agents flake input; bump with
    # `nix flake update llm-agents` instead of opencode's self-updater
    settings.autoupdate = false;
  };

  programs.claude-code = {
    enable = true;
    package = pkgs.llm-agents.claude-code;
    enableMcpIntegration = true;
    plugins.i-have-adhd = adhdPlugin;
    settings = {
      tui = "fullscreen";
      statusLine = {
        type = "command";
        command = "${pkgs.llm-agents.ccstatusline}/bin/ccstatusline";
        padding = 0;
      };
      attribution = {
        commit = "";
        pr = "";
        # commit/pr only blank the Co-Authored-By text; the Claude-Session
        # trailer on web and Remote Control sessions is its own toggle
        sessionUrl = false;
      };
    };
  };

  # Always-on flags read by the i-have-adhd hook/plugin
  home.file.".claude/.i-have-adhd-always".text = "";
  xdg.configFile."opencode/.i-have-adhd-always".text = "";
  # OpenCode "clone" install method: loader re-exporting the repo's plugin
  xdg.configFile."opencode/plugins/i-have-adhd.js".text = ''
    export { default } from '${adhdPlugin}/.opencode/plugins/i-have-adhd.mjs';
  '';

  # ccstatusline rewrites its own settings.json on every run (schema
  # migration/normalization). A home-manager xdg.configFile symlink points
  # into the read-only nix store, so that write fails with EACCES and
  # ccstatusline falls back to showing "invalid config" in the statusline.
  # Seed a real, writable copy instead; leave it alone once it exists so
  # ccstatusline's own rewrites (and any in-app edits) stick.
  home.activation.ccstatuslineConfig = lib.hm.dag.entryAfter ["writeBoundary"] ''
    target="$HOME/.config/ccstatusline/settings.json"
    if [ ! -e "$target" ] || [ -L "$target" ]; then
      run mkdir -p "$(dirname "$target")"
      run install -m 0644 ${./ccstatusline-config.json} "$target"
    fi
  '';
}
