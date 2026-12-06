# An advanced mailserver, with calDAV, cardDAV and integrated RSVP support (so calendars, contacts, and replying yes/no/maybe to events)
# See also simple-nixos-mailserver (mailserver/default.nix) for a simpler mailserver system.
# Note: can use bulwark, and maybe also roundcube as webmail client
{ config, inputs, system, lib, pkgs, ... }: let
  cfg = config.my.services.stalwart;

  variant = type: value: { "@type" = type; } // value;

  mailOption = with lib; types.submodule({ name, ... }: {
    options = {
      name = mkOption {
        type = str;
        description = "email name (part before @-sign)";
        default = name;
      };
      description = mkOption {
        type = types.str;
        default = "";
        description = "optional description of email";
      };
    };
  });

  userOption = with lib; types.submodule({ name, ... }: {
    options = {
      name = mkOption {
        type = types.str;
        description = "name of user, also used as their primary email name (part before @-sign)";
        default = name;
      };
      credentials = mkOption {
        type = with types; listOf str;
        description = "stalwart user credentials (must be a path) ";
      };
      role = mkOption {
        type = types.enum [ "user" "admin" ];
        default = "user";
        description = "allowed roles";
      };
      aliases = mkOption {
        type = with types; attrsOf mailOption;
        default = {};
        description = "alternative aliases for this mail-address";
      };
      description = mkOption {
        type = types.str;
        default = "";
        description = "optional description of account";
      };

      send-only = mkEnableOption "if set, account can only send email (not receive it)";
    };
  });
in {
  options.my.services.stalwart = with lib; {
    enable = mkEnableOption "stalwart mailserver";

    package = mkOption {
      type = types.package;
      default = pkgs.stalwart_1;
      description = "Package to use";
    };

    data-dir = mkOption {
      type = types.str;
      default = "/data/stalwart";
      description = "Path to store internal data.";
    };

    webserver = {
      enable = mkEnableOption "A web interface for stalwart mailserver";
      port = mkOption {
        type = types.port;
        default = 8080;
        description = "Internal port";
      };
    };

    domain-prefix = mkOption {
      type = types.str;
      description = "Prefix to add to config.networking.domain for mail routing";
      example = "mail";
    };

    users = mkOption {
      type = with types; attrsOf userOption;
      description = "user definitions";
      example = lib.literalExpression ''
        {
          "user1" = {
            role = "admin";
            description = "A priviledged administrator";
          };
        }
      '';
    };
    # # TODO: verify how to create passwords 
    # admin-password = mkOption {
    #   type = types.str;
    #   description = "Path to htpasswd file with admin password. The contents must look like 'user:pass'. Use `htpasswd -nB <user>` to create.";
    # };

    # dkim-key = mkOption { # TODO: pass dkim-keys as nix-secrets for reversible build?
    #   type = types.str;
    #   description = "Path to htpasswd file with dkim key. The contents must look like 'key'. Use `htpasswd -nB <user>` to create.";
    # };

    useACMEHost = mkOption {
      type = types.str;
      example = "my.place";
      description = "The ACME hostname to use certificates from (see also `https://nixos-mailserver.readthedocs.io/en/nixos-26.05/options.html#cmdoption-arg-mailserver.x509.useACMEHost`)";
    };

    extraConfig = mkOption {
      type = with types; attrs;
      example = "Extra configuration to add to mailserver. See for options: https://nixos-mailserver.readthedocs.io/en/latest/options.html";
      default = {};
      description = "List of session names and commands to execute after-login";
    };

    state-version = mkOption {
      type = types.str;
      description = "Stateversion of mailserver. See also: https://nixos-mailserver.readthedocs.io/en/latest/migrations.html";
      example = "26.11";
    };

    backup-routes = mkOption {
      type = with types; listOf str;
      description = "Restic backup routes to use for this data.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = cfg.enable -> builtins.elem 993 config.networking.firewall.allowedTCPPorts;
        message = "Open port `993` in your firewall to allow IMAP communication with clients.";
      }
      {
        assertion = cfg.webserver.enable -> builtins.elem 587 config.networking.firewall.allowedTCPPorts;
        message = "Open port `587` in your firewall to allow mail submissions to the mailserver with STARTTLS.";
      }
      {
        assertion = cfg.webserver.enable -> builtins.elem 465 config.networking.firewall.allowedTCPPorts;
        message = "Open port `465` in your firewall to allow mail submissions to the mailserver with implicit TLS";
      }
      {
        assertion = builtins.length (builtins.attrNames (lib.filterAttrs (k: v: v.send-only && v.role != "user") cfg.users)) == 0;
        message = "send-only accounts can only be users, not admins. Found admin + send-only accounts: " + builtins.toString (builtins.attrNames (lib.filterAttrs (k: v: v.send-only && v.role != "user") cfg.users));
      }
    ];
    services.stalwart = (lib.mkMerge [
      {
        # guidance available at: https://wiki.nixos.org/wiki/Stalwart
        enable = true;
        package = cfg.package;
        dataDir = cfg.data-dir;
        stateVersion = cfg.state-version;
        # credentials = {
        #   admin_pass = cfg.admin-password;
        #   dkim_key = cfg.dkim-key;
        # };

        settings = {
          singletons = {
            systemsettings = {
              defaultHostname = "${cfg.domain-prefix}.${config.networking.domain}";
              defaultDomainId = "#main-domain";
              defaultCertificateId = "#main-cert";
            };
            calendar = { # no need for per-user calendar config. It is automatically created. Here we put global calendar settings.
              defaultDisplayName = "calendar";
            };
            # http.useXForwarded = true; # TODO: use?
            # mtasts.mode = "enforce";
          };
          objects = let
            reconcile = toggle: matchlist: attrs: { reconcile = toggle; match = if builtins.isString matchlist then [ matchlist ] else matchlist; objects = attrs; };
            reconcile-match = matchlist: attrs: reconcile true matchlist attrs;
            reconcile-no = matchlist: attrs: reconcile false matchlist attrs;
          in {
            role = {
              "send-only" = {
                description = "For accounts that should only be able to send email, not receive it.";
                enabledPermissions = {
                  authenticate = true;
                  emailSend = true;
                };
                disabledPermissions.emailReceive = true; # explicit deny receiving email
              };
            };
            # see objects to be defined at: https://stalw.art/docs/ref/
            tracer = reconcile-match "type" { # todo: reconcile like that? or not needed? or what?
              "journal" = { # journal output
                type = lib.mkDefault "journal";
                level = lib.mkDefault "info";
                enable = lib.mkDefault true;
              };
            };

            domain = reconcile-match "name" {
              "main-domain" = {
                isEnabled = true;
                name = "${cfg.domain-prefix}.${config.networking.domain}";
                catchAllAddress = "mail@${config.networking.domain}";
                reportAddressUri = "mailto:mail@${config.networking.domain}";
                subAddressing = variant "Enabled" {};
                dnsManagement = variant "Manual" {};
                certificateManagement = variant "Manual" {};
                dkimManagement = variant "Manual" {};
              };
            };

            certificate = reconcile-match "certificate" {
              "main-cert" = let
                acmeDir = config.security.acme.certs."mijn.place".directory;
              in {
                certificate = variant "File" { filePath = "${acmeDir}/fullchain.pem"; };
                privateKey = variant "File" { filePath = "${acmeDir}/key.pem"; };
              };
            };

            http = lib.mkIf cfg.webserver.enable { # definition for Admin API.
              bind = [ "127.0.0.1:${builtins.toString cfg.webserver.port}" ];
              protocol = "http";
            };

            account = let
              mkMail = domainId: name: { ... } @ args: {
                enable = true;
                name = args.name;
                description = args.description;
                domainId = args.domainId;
              };
              mkUser = name: { ... } @ args: variant "User" rec {
                name = args.name;
                credentials = builtins.map (item: (variant "Password" { secret = "%{file:${item}}%"; })) args.credentials;
                domainId = "#main-domain";
                roles = if args.send-only then variant "Custom" { roleIds = { "#send-only" = true; }; } else variant args.role {}; # TODO: may need a first capital letter, e.g. "User" instead of "user"
                permissions = variant "Inherit" { };
                aliases = lib.mapAttrsToList (mkMail domainId) args.aliases;
                description = args.description;
                # encryptionAtRest = ; # TODO: is this interesting? How are backups handled in this case?
              };
            in reconcile-no [ "name" "domainId" ] (lib.mapAttrs mkUser cfg.users);
            # NOTE: this allows accounts from webUI to be not-deleted when this conf is activated.

            # TODO something for cardDAV JMAP i.e. contacts: https://stalw.art/docs/collaboration/contact/

            # datastore = { # storage definition for resource 'db'
            #   (variant "postgresql" {
            #     host = "/run/postgresql";
            #     database = "stalwart";
            #     authUsername = "stalwart";
            #   })
            # };
            store."db" = { # storage definition for resource 'db'
              type = "postgresql";
              host = "/run/postgresql";
              database = "stalwart";
              user = "stalwart";
            };
            # directory."internal" = { # directory definition
            #   type = lib.mkDefault "internal"; # local user management
            #   store = lib.mkDefault "db"; # use db for keeping users, groups, permissions.
            # };
            storage = { data = "db"; blob = "db"; fts = "db"; lookup = "db"; directory = "internal"; };

            server = {
              listener.smtp = { bind = [ "[::]:25" ]; protocol = "smtp"; };
              # enable port 465 for SMTP with TLS in wrapper-mode
              listener.submissions = lib.optionalAttrs cfg.webserver.enable { bind = [ "[::]:465" ]; protocol = "smtp"; tls.implicit = true; };
              # enable port 587 for SMTP with STARTTLS
              listener.submission = lib.optionalAttrs cfg.webserver.enable { bind = [ "[::]:587" ]; protocol = "smtp"; };
              listener.imaps = { bind = [ "[::]:993" ]; protocol = "imap"; tls.implicit = true; };

            };
            # note: This should not be required
            # authentication.fallback-admin = {
            #   user = "admin";
            #   secret = "%{file:/run/credentials/stalwart.service/admin-pw}%";
            # };
          };
        };
      }
      cfg.extraConfig
    ]);

    # give stalwart permission to read /var/lib/acme/<domain> certs
    # TODO: is this needed?
    # users.users.stalwart.extraGroups = [ "acme" ];

    my.services.nginx.acme.extra-domains = lib.mkIf cfg.webserver.enable [ "${cfg.domain-prefix}.${config.networking.domain}" ];
    my.services.nginx.virtualHosts.${cfg.domain-prefix} = {
      port = cfg.webserver.port;
      useACMEHost = cfg.useACMEHost;
      extraConfig = { # Roundcube at /, CalDAV/JMAP endpoints go to Stalwart
        # TODO: minimal chance below will actually work
        locations."~ ^/(\\.well-known/(caldav|carddav|jmap)|dav|jmap|api)" = {
          proxyPass = "http://127.0.0.1:${builtins.toString cfg.webserver.port}";
        };
      };
    };

    services.roundcube = lib.mkIf cfg.webserver.enable { # a webmail server
      enable = true;
      # this is the url of the vhost, not necessarily the same as the fqdn of the mailserver
      hostName = "${cfg.domain-prefix}.${config.networking.domain}";
      extraConfig = ''
        # starttls needed for authentication, so fqdn is required to match the certificate
        $config['smtp_server'] = "tls://${cfg.domain-prefix}.${config.networking.domain}";
        $config['smtp_user'] = "%u";
        $config['smtp_pass'] = "%p";
        $config['imap_host'] = "ssl://${cfg.domain-prefix}.${config.networking.domain}:993";
      '';
    };
    # seb TODO: check usability of jails with new server.
    # services.fail2ban.jails = {
    #   "postfix-extra" = {
    #     enabled = true;
    #     settings = {
    #       filter = "postfix"; # uses default-available postfix filter (from fail2ban package).
    #       action = "iptables-allports";
    #       mode = "extra";
    #     };
    #   };
    #   "postfix-sasl-custom" = {
    #     enabled = true;
    #     settings = {
    #       filter = "postfix-sasl-custom";
    #       action = "iptables-allports";
    #       findtime = "2h";
    #       bantime = "10m";
    #       bantime-increment = true;
    #       bantime-maxtime = "5w";
    #       maxretry = 2;
    #     };
    #   };
    #   "dovecot" = {
    #     enabled = true;
    #     settings = {
    #       filter = "dovecot"; # uses default-available dovecot filter (from fail2ban package).
    #       action = "iptables-allports";
    #     };
    #   };
    # };
    # environment.etc."fail2ban/filter.d/postfix-sasl-custom.conf".text = ''
    #   [Definition]
    #   failregex = ^(.*)\[\d+\]: warning: unknown\[<HOST>\]: SASL (?:LOGIN|PLAIN) authentication failed:.*$
    #   journalmatch = _SYSTEMD_UNIT=postfix.service _SYSTEMD_UNIT=postfix@-.service
    # '';

    services.fail2ban.jails."roundcube" = lib.mkIf cfg.webserver.enable {
      enabled = true;
      settings = {
        filter = "roundcube-auth"; # uses default-available dovecot filter by Martin Waschbuesh et al (from fail2ban package).
        action = "iptables-allports";
      };
    };
    my.services.backup.routes = lib.my.toAttrsUniform cfg.backup-routes { paths = [ config.mailserver.storage.path config.mailserver.dkim.keyDirectory ]; };
  };
}
