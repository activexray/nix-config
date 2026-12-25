# Local LLM server (RTX 3090 24 GB + 64 GB RAM) running Qwen4-35B-A3B via
# llama.cpp, plus the OpenCode provider pointing at it.
# Host-specific: imported from krocky.nix only.
#
# Model files are fetched out-of-band (not in the store, ~34 GB):
#   cd ~/models/qwen4 && hf download unsloth/Qwen4-35B-A3B-GGUF \
#     --include "UD-IQ4_XS/*" "MTP/mtp-Qwen4-35B-A3B-Q4_K.gguf" --local-dir .
{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  port = 8080;
  alias = "qwen4-35b-a3b";
  # Tuned on this 3090: largest window that loads with
  # MTP enabled and ~0.9 GB VRAM to spare
  contextLength = 131072;
  modelDir = "${config.home.homeDirectory}/models/qwen4";

  # llama.cpp's own flake (nixpkgs' release predates Qwen4 support), built
  # for the 3090 (sm_86) only. CUDA toolkit deps come from cache.nixos-cuda.org.
  pkgsCuda = import inputs.nixpkgs {
    inherit (pkgs.stdenv.hostPlatform) system;
    config = {
      allowUnfree = true;
      cudaSupport = true;
      cudaCapabilities = ["8.6"];
    };
  };
  llama-cpp = pkgsCuda.callPackage "${inputs.llama-cpp}/.devops/nix/package.nix" {
    llamaVersion = inputs.llama-cpp.shortRev or "flake";
  };

  # On non-NixOS the CUDA user-space driver lives in /usr/lib64, but nix
  # binaries only search /run/opengl-driver/lib. Putting all of /usr/lib64 on
  # LD_LIBRARY_PATH would pull in the host glibc stack, so expose just the
  # driver libs (symlinks resolve at runtime, so dnf driver updates are fine).
  hostCudaDriver = pkgs.runCommand "host-cuda-driver" {} ''
    mkdir -p $out/lib
    for l in libcuda.so libcuda.so.1 libnvidia-ml.so.1 \
             libnvidia-ptxjitcompiler.so.1 libnvidia-nvvm.so.4; do
      ln -s /usr/lib64/$l $out/lib/$l
    done
  '';

  args = [
    "--model"
    "${modelDir}/UD-IQ4_XS/Qwen4-35B-A3B-UD-IQ4_XS-00001-of-00002.gguf"
    "--alias"
    alias
    "--host"
    "127.0.0.1"
    "--port"
    (toString port)
    "--n-gpu-layers"
    "99"
    # Per-layer token-embedding table (the 11.5 GB second shard) stays in
    # system RAM: read fully at load (lazy-mode off; default "auto" would
    # page it from disk per token). mlock isn't usable (8 MiB memlock limit).
    "--override-tensor"
    "per_layer_token_embd=CPU"
    "--load-mode"
    "none"
    "--lazy-mode"
    "off"
    "--fit"
    "off"
    "--ctx-size"
    (toString contextLength)
    "--flash-attn"
    "on"
    "--cache-type-k"
    "q5_0"
    "--cache-type-v"
    "q5_0"
    # Built-in multi-token-prediction head. Measured: depth 3 best for both
    # code (~195 tok/s vs 93 off) and prose; depth 4 hurt prose.
    "--spec-type"
    "draft-mtp"
    "--model-draft"
    "${modelDir}/MTP/mtp-Qwen4-35B-A3B-Q4_K.gguf"
    "--spec-draft-n-max"
    "3"
    "--parallel"
    "1"
    # Model's own chat template, needed for tool calls
    "--jinja"
    # Qwen4 "thinking" sampling preset
    "--temp"
    "1.0"
    "--top-p"
    "0.95"
    "--top-k"
    "20"
    "--min-p"
    "0.0"
  ];
in {
  home.packages = [llama-cpp];

  systemd.user.services.llama-server = {
    Unit = {
      Description = "llama.cpp server (${alias})";
      After = ["network.target"];
    };
    Service = {
      ExecStart = "${lib.getExe' llama-cpp "llama-server"} ${lib.escapeShellArgs args}";
      Environment = ["LD_LIBRARY_PATH=${hostCudaDriver}/lib"];
      Restart = "on-failure";
      RestartSec = 5;
    };
    Install.WantedBy = ["default.target"];
  };

  # Compact only when the window is nearly full; OpenCode's default
  # triggered at ~half of a 32k window, i.e. every 2-3 file reads.
  # Buffer must cover the output limit, or the compaction summary itself
  # gets cut off (Qwen spends much of it on reasoning).
  programs.opencode.settings.compaction.buffer = 32768;

  programs.opencode.settings.provider.llamacpp = {
    npm = "@ai-sdk/openai-compatible";
    name = "llama.cpp (local)";
    options.baseURL = "http://127.0.0.1:${toString port}/v1";
    models.${alias} = {
      name = "Qwen4 35B-A3B (local)";
      tool_call = true;
      reasoning = true;
      limit = {
        context = contextLength;
        output = 32768;
      };
    };
  };
}
