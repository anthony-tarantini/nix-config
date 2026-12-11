# Home Manager settings for the work machine only.
{ config, inputs, pkgs, ... }:
{
  # Git email and GitLab SSH host live outside the repo (see `work-local` in flake.nix)
  imports = [
    "${inputs.work-local}/home.nix"
    ./buzz.nix
    ./cargo-sweep.nix
  ];

  home.stateVersion = "26.05";

  # Node 22 runs the hub's databaseaccess MCP plugin for Claude Code. The
  # hub requires 22.19+ (for --use-system-ca).
  home.packages = [ pkgs.nodejs_22 ];

  # Zed needs this under WSL (no real GPU)
  home.sessionVariables.ZED_ALLOW_EMULATED_GPU = "1";

  # Windows Downloads and Pictures, linked into ~ so files need no copying
  home.file."Downloads".source = config.lib.file.mkOutOfStoreSymlink "/mnt/c/Users/t2tct/Downloads";
  home.file."Pictures".source = config.lib.file.mkOutOfStoreSymlink "/mnt/c/Users/t2tct/Pictures";

  # kubectl merges these in memory; switch with `kubectl config use-context`.
  # - Windows kubeconfig, read in place: the kind cluster in Podman Desktop's
  #   machine works here (its API server is published on 127.0.0.1) and stays
  #   current when kind recreates it on a new port. First, so it holds the
  #   default current-context and is where `kubectl config` writes changes.
  # - ~/.kube/workspace: the remote dev cluster.
  home.sessionVariables.KUBECONFIG = builtins.concatStringsSep ":" [
    "${config.home.homeDirectory}/.kube/local"
    "${config.home.homeDirectory}/.kube/fellowship"
  ];

  # kubectl and docker-compose aliases (k, kgp, dcup, ...), and the current
  # kube context and namespace in the prompt
  programs.zsh.oh-my-zsh.plugins = [ "kubectl" "docker-compose" ];
  programs.starship.settings.kubernetes.disabled = false;

  # Which nixosConfiguration the nix-* shell helpers act on
  home.sessionVariables.NIX_FLAKE_HOST = "work";

  # The corporate firewall blocks the public npm and NuGet registries, so use
  # the internal registries. Settings follow McMaster's project .npmrc /
  # NuGet.Config. Bun also reads ~/.npmrc.
  home.file.".npmrc".text = ''
    registry=https://mcm-npm.int.mcmaster.com/
    ignore-scripts=true
    maxsockets=4
    fetch-retries=5
    fetch-retry-mintimeout=2000
    fetch-retry-maxtimeout=30000
  '';

  home.file.".nuget/NuGet/NuGet.Config".text = ''
    <?xml version="1.0" encoding="utf-8"?>
    <configuration>
      <packageSources>
        <clear />
        <add key="mcm-nuget" value="https://mcm-nuget.int.mcmaster.com/v3/index.json" protocolVersion="3" />
        <add key="McMaster GitLab" value="https://mcmapplicationsgitlab.int.mcmaster.com/api/v4/projects/3/packages/nuget/index.json" protocolVersion="3" />
      </packageSources>
    </configuration>
  '';

  programs.zsh = {
    # Docker Desktop runs Windows containers, which listen only on a Windows
    # named pipe that the Linux CLI can't open. Use the Windows CLI instead.
    # The docker-compose alias also covers the oh-my-zsh plugin's dcup etc.
    shellAliases = {
      docker = "'/mnt/c/Program Files/Docker/Docker/resources/bin/docker.exe'";
      docker-compose = "'/mnt/c/Program Files/Docker/Docker/resources/bin/docker.exe' compose";
    };

    # Wave Terminal: WSL connections ignore the block's cmd:cwd, so splits and
    # widgets would always start in ~. Read it ourselves and cd there.
    initContent = ''
      if [[ -n "$WAVETERM_BLOCKID" ]] && (( $+commands[wsh] )); then
        _wave_cwd="$(wsh getmeta --raw cmd:cwd 2>/dev/null)"
        [[ -n "$_wave_cwd" && -d "$_wave_cwd" && "$_wave_cwd" != "$PWD" ]] && cd -- "$_wave_cwd"
        unset _wave_cwd
      fi
    '';
  };

}
