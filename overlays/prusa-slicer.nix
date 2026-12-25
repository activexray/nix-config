# Clang 23 tries to deduce L from the `point` argument of line_alg helpers in
# Line.hpp, which fails when callers pass an Eigen expression (e.g. .cast<>()).
# Wrap the parameter in common_type_t to make it a non-deduced context, so L
# comes from `line` only and the expression converts implicitly.
# Drop once nixpkgs/upstream PrusaSlicer fixes it.
final: prev: {
  prusa-slicer = prev.prusa-slicer.overrideAttrs (old: {
    postPatch =
      (old.postPatch or "")
      + ''
        substituteInPlace src/libslic3r/Line.hpp \
          --replace-fail 'const Vec<Dim<L>, Scalar<L>> &point' \
                         'const std::common_type_t<Vec<Dim<L>, Scalar<L>>> &point'
      '';
  });
}
