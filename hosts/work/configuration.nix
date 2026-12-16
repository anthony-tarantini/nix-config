# Work machine: NixOS-WSL on Windows.
{ lib, inputs, pkgs, user, ... }:
{
  # WSL
  wsl.enable = true;
  wsl.defaultUser = user;
  wsl.useWindowsDriver = true;
  wsl.extraBin = [ { src = "${pkgs.coreutils}/bin/test"; } ];

  # GPU through the Windows driver (WSLg)
  hardware.graphics.enable = true;
  # /dev/dri/card0 is root:video; without it WebKit apps (Buzz) can't open the GPU.
  users.users.${user}.extraGroups = [ "video" "render" ];

  # Docker CLI talking to Docker Desktop's daemon on Windows, kept for Windows
  # containers. Linux containers go through Podman (below). `podman compose`
  # also runs docker-compose.
  environment.systemPackages = with pkgs; [
    docker-client
    docker-compose
  ];

  # Podman runs containers in Podman Desktop's machine on Windows, not nested
  # in this distro. The machine shares its rootless socket with every WSL
  # distro. `--remote=false` doesn't override this; to reach the local engine,
  # point CONTAINERS_CONF_OVERRIDE at a file setting `[engine] remote = false`.
  virtualisation.containers.containersConf.settings.engine = {
    remote = true;
    active_service = "windows";
    service_destinations.windows.uri =
      "unix:///mnt/wsl/podman-sockets/podman-linux-containers/podman-user.sock";
  };

  # Corporate CA certificates, kept outside the repo (see `work-local` in flake.nix)
  security.pki.certificateFiles =
    let
      dir = "${inputs.work-local}/certs";
      files = builtins.attrNames (builtins.readDir dir);
    in
    map (f: "${dir}/${f}") (builtins.filter (lib.hasSuffix ".pem") files);

  environment.variables = {
    SSL_CERT_FILE = "/etc/ssl/certs/ca-certificates.crt";
    NODE_EXTRA_CA_CERTS = "/etc/ssl/certs/ca-certificates.crt";
    REQUESTS_CA_BUNDLE = "/etc/ssl/certs/ca-certificates.crt";
  };

  # This value determines the NixOS release from which the default
  # settings for stateful data were taken. Leave it at the release of
  # this machine's first install.
  system.stateVersion = "26.05";
}
