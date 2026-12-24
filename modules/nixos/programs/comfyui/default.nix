{ config, lib, pkgs, inputs, system, ... }: let
  cfg = config.my.programs.comfyui;
  is-amd = cfg.gpu-type == "amd";
  is-nvidia = cfg.gpu-type == "nvidia";
  is-intel = cfg.gpu-type == "intel";
  is-none = cfg.gpu-type == "none";
  # patched gguf reading, to not have hardcoded max 4 dimensions... they really should fix that upstream.
  patched-comfyui-gguf = pkgs.stdenv.mkDerivation {
    name = "comfyui-gguf-patched";
    src = pkgs.fetchFromGitHub { owner = "city96"; repo = "ComfyUI-GGUF"; rev = "6ea2651e7df6"; hash = "sha256-/ZwecgxTTMo9J1whdEJci8lEkOy/yP+UmjbpOAA3BvU="; };
    installPhase = ''
      mkdir -p $out
      cp -r ./* $out/
      substituteInPlace $out/loader.py --replace-fail "reader = gguf.GGUFReader(path)" "gguf.gguf_reader.GGML_MAX_DIMS = 8; reader = gguf.GGUFReader(path)"
    '';
  };
  patchComfyPackage = pkg:
    pkgs.runCommand "${pkg.name}-gguf-patched" { } ''
      mkdir -p $out && cp -rs ${pkg}/* $out/ && chmod -R u+w $out/bin
      sed -i -E 's|ComfyUI-GGUF=/nix/store/[^"]+|ComfyUI-GGUF=${patched-comfyui-gguf}|g' $out/bin/*
      grep -rq "ComfyUI-GGUF=${patched-comfyui-gguf}" $out/bin/ || { echo "ERROR: ComfyUI-GGUF replacement failed"; exit 1; }
    '';
in {
  options.my.programs.comfyui = with lib; {
    enable = mkEnableOption "comfyui configuration";
    gpu-type = mkOption {
      type = types.enum [ "amd" " nvidia" "intel" "none" ];
      description = "the GPU type to use with this service. None = CPU usage only.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = cfg.gpu-type == "amd";
        message = "only amd supported for now for this module config. I need to check out the nvidia system/kernel/driver stuff needed for this package. Same goes for intel GPUs.";
      }
    ];

    nix.settings.extra-substituters = [ "https://comfyui.cachix.org" ];
    nix.settings.extra-trusted-public-keys = [ "comfyui.cachix.org-1:33mf9VzoIjzVbp0zwj+fT51HG0y31ZTK3nzYZAX0rec=" ];

    environment.systemPackages = with pkgs; lib.optionals is-amd [
      (patchComfyPackage inputs.comfyui-nix.packages.${system}.rocm)
      rocmPackages.clr
      rocmPackages.hipblas
      rocmPackages.rocblas
      rocmPackages.miopen
    ] ++ lib.optionals is-nvidia [
      (patchComfyPackage inputs.comfyui-nix.packages.${system}.cuda)
    ] ++ lib.optionals is-intel [
      (patchComfyPackage inputs.comfyui-nix.packages.${system}.xpu)
    ] ++ lib.optionals is-none [
      (patchComfyPackage inputs.comfyui-nix.packages.${system}.default) # CPU only
    ];

    # may run comfyui with:
    /*
    comfyui --base-directory ~/comfyui \
      --use-pytorch-cross-attention \
      --bf16-vae \
      --enable-manager \
      --open
    */
    environment.sessionVariables = { # specific RDNA 4 (RX 9070XT) environment variables TODO: make configurable, move this specific stuff to main config
      HSA_OVERRIDE_GFX_VERSION = "12.0.1";
      PYTORCH_ROCM_ARCH = "gfx1201";
      PYTORCH_HIP_ALLOC_CONF = "expandable_segments:True";
      TORCH_ROCM_AOTRITON_ENABLE_EXPERIMENTAL = "1";
    };
  };
}
