# Skip a test that fails in the build sandbox.
final: prev: {
  neocmakelsp = prev.neocmakelsp.overrideAttrs (old: {
    checkFlags = (old.checkFlags or []) ++ ["--skip=document_link::tests::test_document_link_search"];
  });
}
