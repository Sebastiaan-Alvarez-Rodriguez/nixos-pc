{ pkgs, ... }: {
  
  # functional
  bind-port-override = pkgs.callPackage ./bind-port-override { };
  breeze-obsidian-cursor = pkgs.callPackage ./breeze-obsidian-cursor { };
  ddclient = pkgs.callPackage ./ddclient { };

  house-model = pkgs.callPackage ./house-model { };
  i8kutils = pkgs.callPackage ./i8kutils { };

  kitchenowl-desktop = pkgs.callPackage ./kitchenowl/frontend { targetFlutterPlatform = "linux"; };
  kitchenowl-web = pkgs.callPackage ./kitchenowl/frontend { targetFlutterPlatform = "web"; };
  kitchenowl-backend = pkgs.callPackage ./kitchenowl/backend { };

  # WIP
  emhass = pkgs.callPackage ./emhass { };
  stremio-service = pkgs.callPackage ./stremio-service { };
  stremio-web = pkgs.callPackage ./stremio-web { };

  # example materials
  bw-pass = pkgs.callPackage ./bw-pass { };
  dragger = pkgs.callPackage ./dragger { };
  i3-get-window-criteria = pkgs.callPackage ./i3-get-window-criteria { };
  matrix-notifier = pkgs.callPackage ./matrix-notifier { };
  osc52 = pkgs.callPackage ./osc52 { };
  osc777 = pkgs.callPackage ./osc777 { };
  rbw-pass = pkgs.callPackage ./rbw-pass { };
}
