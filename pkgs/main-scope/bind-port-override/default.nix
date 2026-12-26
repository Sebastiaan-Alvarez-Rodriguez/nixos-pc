{ lib, stdenv, makeWrapper, }:
stdenv.mkDerivation (finalAttrs: {
  pname = "bind-port-override";
  version = "1.0.0";

  src = ./bind_override.c;

  nativeBuildInputs = [ makeWrapper ];

  dontUnpack = true;

  buildPhase = ''
    runHook preBuild
    $CC -shared -fPIC -O2 "$src" -o libbindoverride.so -ldl
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/lib" "$out/bin"
    install -m 0755 libbindoverride.so "$out/lib/libbindoverride.so"

    cat > "$out/bin/bind-port-override" << 'EOF'
    #! /bin/sh
    exec "$@"
    EOF
    chmod +x "$out/bin/bind-port-override"

    wrapProgram "$out/bin/bind-port-override" --prefix LD_PRELOAD : "$out/lib/libbindoverride.so"

    runHook postInstall
  '';

  meta = {
    description = ''
      LD_PRELOAD shim to pin ephemeral bind() ports and filter getifaddrs() interfaces.
      Use BIND_PORT_OVERRIDE_PORT env var to set the port (if it is already in use, uses next free port (max 100 ports from specified port)).
      Use BIND_PORT_OVERRIDE_INTERFACE to override the interface address to use.
      Use BIND_ALLOW_IFACE to override the interface name.
      Just load this .so file using LD_PRELOAD to inject in an executable.
    '';
    license = lib.licenses.mit;
    mainProgram = "bind-port-override";
    platforms = lib.platforms.linux;
  };
})
