{ config, inputs, lib, pkgs, system, ... }: let
  cfg = config.my.system.home;
in {
  imports = [
    inputs.home-manager.nixosModules.home-manager # enable home-manager options
  ];

  options.my.system.home = with lib; {
    users = mkOption {
      type = with types; attrs;
      default = {};
      example = litteralExample ''
        {
          users."testname" = { ... }: {
            my.home.some.module.option.enable = true;
          };
        }
      '';
      description = "user configurations";
    };
  };

  config = {
    home-manager = {
      useGlobalPkgs = true; # keep this, do not use home-manager imports (use their nixos equivalent, see stylix for example)
      useUserPackages = true;
      extraSpecialArgs = { inherit inputs; };
      backupFileExtension = "hm-bkp";
      overwriteBackup = true;
      
      users = cfg.users;
    };
    environment.pathsToLink = ["/share/applications" "/share/xdg-desktop-portal"];
  };
}
