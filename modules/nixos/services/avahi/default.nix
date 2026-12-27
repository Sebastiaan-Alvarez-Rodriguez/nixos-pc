# A m-DNS server, which allows applications to advertise servicesy other LAN clients 
{ config, lib, ... }: let
  cfg = config.my.services.avahi;
in {
  options.my.services.avahi = with lib; {
    enable = mkEnableOption "avahi mDNS";
    host = mkOption {
      type = types.str;
      default = config.networking.hostName;
      description = "Hostname part used in advertisements (<hostname>.<domain>)";
      example = "h";
    };
    domain = mkOption {
      type = types.str;
      default = "local";
      description = "Domainname part used in advertisements (<hostname>.<domain>)";
      example = "mijn.place";
    };

    allow-interfaces = mkOption {
      type = with types; nullOr (listOf str);
      default = null;
      description = "List of network interfaces that should be checked by avahi for services. If `null`, all local interfaces except loopback and point-to-point will be used.";
    };
    deny-interfaces = mkOption {
      type = with types; nullOr (listOf str);
      default = null;
      description = "List of network interfaces that should not be checked by avahi. `allow-interfaces` takes precedence if set.";
    };

    extra-service-files = mkOption {
      type = with types; attrsOf (either str path);
      default = { };
      description = "Specify custom service definitions which are placed in the avahi service directory. See the {manpage}`avahi.service(5)` manpage for detailed information.";
    };
  };
    
  config = lib.mkIf cfg.enable {
    services = {
      avahi = {
        enable = true;
        extraServiceFiles = cfg.extra-service-files;
        openFirewall = true; # NOTE: this opens 5353 udp. Ensure no WAN traffic can enter here.
        nssmdns4 = true;
        settings = {
          server = {
            host-name = cfg.host;
            domain-name = cfg.domain;
            allow-interfaces = cfg.allow-interfaces;
            deny-interfaces = cfg.deny-interfaces;
            enable-dbus = true;
            use-ipv4 = true;
            use-ipv6 = true;
          };
          publish = {
            publish-addresses = true;
            publish-domain = true;
            publish-hinfo = false;
            publish-workstation = false;
            disable-publishing = false; # otherwise services cannot publish themselves
            disable-user-service-publishing = false;
          };
        };
      };
      dbus.enable = true; # for configuring new services through dbus
    };
  };
}
