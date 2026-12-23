# Default rdn (graphical) user configuration
{ inputs, config, lib, pkgs, ...}: let
  # pkgs-unstable = import inputs.nixpkgs-unstable {
  #   system = pkgs.stdenv.hostPlatform.system;
  #   config.allowUnfree = true;
  # };
in {
  home.packages = with pkgs; [
    chromium
    # droidcam
    galculator
    gamemode
    gparted
    heroic
    # hotspot
    # jetbrains.idea-community
    joplin-desktop
    # logiops
    # proton-caller
    qbittorrent
    rustdesk-flutter
    # telegram-desktop # alternative: kotatogram-desktop
    signal-desktop
    # teams-for-linux
    teamspeak6-client
    # pkgs-unstable.teamspeak6-client

    tor-browser
    vlc
  ];
  
}
