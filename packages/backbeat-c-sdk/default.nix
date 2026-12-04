{
  lib,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  sqlite,
  zstd,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "backbeat-c-sdk";
  version = "1.0.1";

  src = fetchFromGitHub {
    owner = "zkldi";
    repo = "backbeat";
    rev = "v${finalAttrs.version}";
    hash = "sha256-BdaEchC/ctIF+sEYQISDe15WKPMc9HjvGrYkRAt1i/E=";
  };

  cargoHash = "sha256-f3EmKr982nHYnWF810QrlqP31sVOX+oVQ2Agws/82eE=";

  # Upstream forces clang + lld for x86_64-linux; use the stdenv toolchain.
  postPatch = ''
    rm .cargo/config.toml
  '';

  nativeBuildInputs = [
    pkg-config
    rustPlatform.bindgenHook # libsqlite3-sys runs bindgen
  ];
  buildInputs = [sqlite zstd];

  cargoBuildFlags = ["-p" "backbeat_c_sdk"];
  # Tests exercise the server client; not needed for the C SDK artifact.
  doCheck = false;

  # build.rs embeds the commit hash (no .git in the fetched source) and
  # copies the cbindgen-generated header to BKB_HEADER_PATH.
  env.BKB_LIBCOMMIT_HASH = "0639355a1e72f083aa4d8ef6cdfd3631c6a72e8b";
  preBuild = ''
    export BKB_HEADER_PATH="$NIX_BUILD_TOP/backbeat.h"
  '';

  # Lay out the same tree as upstream's release zip so USC's
  # find_package(Backbeat CONFIG) works via Backbeat_DIR.
  installPhase = ''
    runHook preInstall
    mkdir -p $out/lib/cmake/Backbeat $out/include
    cp "$(find target -path '*/release/libbackbeat_c_sdk.a' | head -n1)" $out/lib/
    cp "$NIX_BUILD_TOP/backbeat.h" $out/include/backbeat.h
    cp rust/backbeat_c_sdk/cmake/*.cmake $out/lib/cmake/Backbeat/

    # The staticlib references libzstd (zstd-sys links the system lib), but
    # upstream's targets file omits it. BackbeatTargets.cmake appends
    # _backbeat_extra_libraries to the link interface; set it in the config.
    sed -i '1i set(_backbeat_extra_libraries "${lib.getLib zstd}/lib/libzstd.so")' \
      $out/lib/cmake/Backbeat/BackbeatConfig.cmake
    runHook postInstall
  '';

  meta = {
    description = "C SDK for Backbeat, a format for sharing rhythm game charts";
    homepage = "https://github.com/zkldi/backbeat";
    license = lib.licenses.gpl3Only;
    platforms = lib.platforms.linux;
  };
})
