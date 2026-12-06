# System-related modules
{ ... }:  {
  imports = [
    ./boot
    ./docker
    ./packages
    ./podman
    ./polkit
    ./printing
    ./stylix
  ];
}
