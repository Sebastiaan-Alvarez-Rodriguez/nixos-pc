{ inputs, ... }:
self: prev: {
  pythonPackagesExtensions = prev.pythonPackagesExtensions ++ [
    (pyFinal: pyPrev: {
      gguf = pyPrev.gguf.overridePythonAttrs (old: {
        postPatch = (old.postPatch or "") + ''
          substituteInPlace gguf/constants.py \
            --replace-fail "GGML_MAX_DIMS = 4" "GGML_MAX_DIMS = 8"
        '';
      });
    })
  ];
}
