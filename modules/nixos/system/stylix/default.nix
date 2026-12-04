# Apply styles over many packages
# For all supported packages (and configuration options per package),
# see the Reference > Modules here: https://nix-community.github.io/stylix/options/modules/alacritty.html 
{ config, lib, inputs, pkgs, ... }: let
  cfg = config.my.system.stylix;
  fallback-theme = "nord"; # use nord theme if a users home-module stylix does not define a scheme
in {
  imports = [ inputs.stylix.nixosModules.stylix ];

  options.my.system.stylix = with lib; {
    enable = mkEnableOption "stylix system";
  };

  config.stylix = lib.mkIf cfg.enable {
    enable = true;
    autoEnable = false;
    base16Scheme = "${pkgs.base16-schemes}/share/themes/${fallback-theme}.yaml";
  };
}
