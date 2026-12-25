# rendercanvas 2.7.2 pins flit_core<4; nixpkgs now ships flit_core 4.x.
# Same relaxation as NixOS/nixpkgs#607278 (open). Drop once that lands.
final: prev: {
  pythonPackagesExtensions =
    prev.pythonPackagesExtensions
    ++ [
      (pyFinal: pyPrev: {
        rendercanvas = pyPrev.rendercanvas.overrideAttrs (old: {
          postPatch =
            (old.postPatch or "")
            + ''
              substituteInPlace pyproject.toml \
                --replace-fail 'flit_core >=3.2,<4' 'flit_core >=3.2'
            '';
        });
      })
    ];
}
