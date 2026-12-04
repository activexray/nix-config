{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  pkg-config,
  copyDesktopItems,
  makeDesktopItem,
  freetype,
  SDL2,
  libpng,
  libjpeg,
  zlib,
  libogg,
  libvorbis,
  libarchive,
  iconv,
  openssl,
  curl,
  libcpr,
  rapidjson,
  libx11,
  libGL,
  backbeat-c-sdk,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "unnamed-sdvx-clone";
  version = "0.6.0-unstable-2026-10-24";

  src = fetchFromGitHub {
    owner = "Drewol";
    repo = "unnamed-sdvx-clone";
    rev = "6c3a33f9c66460f13934df034dca7ae3f9a130f9";
    fetchSubmodules = true;
    hash = "sha256-sWEu19a/kaWp/EF/G6E2KwMjFAqQhQGuC13MxnJ+Eg0=";
  };

  nativeBuildInputs = [
    cmake
    pkg-config
    copyDesktopItems
  ];

  buildInputs = [
    freetype
    SDL2
    libpng
    libjpeg
    zlib
    libogg
    libvorbis
    libarchive
    iconv
    openssl
    curl
    libcpr
    rapidjson
    libx11
    libGL
  ];

  cmakeFlags = [
    "-DUSE_SYSTEM_CPR=ON"
    # Use the from-source SDK instead of third_party/backbeat/Backbeat.cmake's
    # prebuilt download (it calls find_package(Backbeat CONFIG) first).
    "-DBackbeat_DIR=${backbeat-c-sdk}/lib/cmake/Backbeat"
  ];

  # Upstream has no install target; the build drops the binary and its
  # runtime assets (audio, fonts, skins, LightPlugins) into <source>/bin.
  installPhase = ''
    runHook preInstall

    mkdir -p $out/share/usc $out/bin
    cp -r ../bin/. $out/share/usc/
    rm -f $out/share/usc/Tests.*

    # USC expects a writable game directory containing its assets (skins
    # are user-editable, and it writes Main.cfg, maps.db, scores next to
    # them). Sync the packaged assets into $XDG_DATA_HOME/usc on launch and
    # point the game there.
    cat > $out/bin/usc-game <<EOF
    #!${stdenv.shell}
    set -e
    DATA_PATH="\''${XDG_DATA_HOME:-\$HOME/.local/share}/usc"
    mkdir -p "\$DATA_PATH"
    for d in audio fonts skins LightPlugins; do
      if [ -d "$out/share/usc/\$d" ]; then
        cp -r --no-preserve=mode "$out/share/usc/\$d" "\$DATA_PATH/"
      fi
    done
    exec "$out/share/usc/usc-game" -gamedir="\$DATA_PATH" "\$@"
    EOF
    chmod +x $out/bin/usc-game

    runHook postInstall
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "unnamed-sdvx-clone";
      exec = "usc-game";
      desktopName = "Unnamed SDVX Clone";
      comment = "Game based on K-Shoot MANIA and Sound Voltex";
      categories = ["Game"];
    })
  ];

  meta = {
    description = "Game based on K-Shoot MANIA and Sound Voltex";
    homepage = "https://github.com/Drewol/unnamed-sdvx-clone";
    # USC is MIT; the statically linked Backbeat SDK is GPL-3.0-only.
    license = with lib.licenses; [mit gpl3Only];
    platforms = lib.platforms.linux;
    mainProgram = "usc-game";
  };
})
