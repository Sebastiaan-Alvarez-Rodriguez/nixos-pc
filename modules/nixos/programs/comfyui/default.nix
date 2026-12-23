{ config, lib, pkgs, inputs, system, ... }: let
  cfg = config.my.programs.comfyui;
  is-amd = cfg.gpu-type == "amd";
  is-nvidia = cfg.gpu-type == "nvidia";
  is-intel = cfg.gpu-type == "intel";
  is-none = cfg.gpu-type == "none";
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
      inputs.comfyui-nix.packages.${system}.rocm
      rocmPackages.clr
      rocmPackages.hipblas
      rocmPackages.rocblas
      rocmPackages.miopen
    ] ++ lib.optionals is-nvidia [
      inputs.comfyui-nix.packages.${system}.cuda
    ] ++ lib.optionals is-intel [
      inputs.comfyui-nix.packages.${system}.xpu
    ] ++ lib.optionals is-none [
      inputs.comfyui-nix.packages.${system}.default # CPU only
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
