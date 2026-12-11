# Settings shared by every host.
{ pkgs, user, unstable, inputs, ... }:
{
  # Nixpkgs
  nixpkgs.config.allowUnfree = true;
  nixpkgs.config.permittedInsecurePackages = [
    "electron-40.10.5"
  ];

  # Nix
  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];
  nix.settings.auto-optimise-store = true;

  # Flake-only: no nix-channel. NIX_PATH and the registry point at the
  # flake's pinned nixpkgs (nixpkgs=flake:nixpkgs).
  nix.channel.enable = false;

  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 14d";
  };

  # System
  time.timeZone = "America/Chicago";
  environment.pathsToLink = [ "/share/zsh" ];
  environment.localBinInPath = true;
  environment.systemPackages = with pkgs; [
    gcc # C linker for Rust build scripts (cc)
  ];

  # Fonts for Linux GUI apps (T3 Code, Zed, Geary). Listed explicitly so
  # "monospace" resolves to a Nerd Font and prompt icons render, even where
  # the default font packages are off (NixOS-WSL disables them).
  fonts.packages = with pkgs; [
    nerd-fonts.jetbrains-mono
    nerd-fonts.symbols-only # icon fallback for fonts without Nerd glyphs
    dejavu_fonts
    noto-fonts-color-emoji
  ];
  fonts.fontconfig.defaultFonts = {
    monospace = [ "JetBrainsMonoNL Nerd Font Mono" "Symbols Nerd Font Mono" "DejaVu Sans Mono" ];
    sansSerif = [ "DejaVu Sans" ];
    serif = [ "DejaVu Serif" ];
    emoji = [ "Noto Color Emoji" ];
  };

  # Email GUI (NixOS-level: also enables gnome-keyring + dconf). See home/email.nix.
  programs.geary.enable = true;
  programs.nix-ld.enable = true;
  # Hermit and other prebuilt tools call FHS paths like /bin/ln and /usr/bin/basename.
  services.envfs.enable = true;

  # Podman: rootless, daemonless containers. No dockerCompat, so `docker`
  # stays free for whatever Docker CLI a host installs.
  virtualisation.podman = {
    enable = true;
    defaultNetwork.settings.dns_enabled = true; # containers resolve each other by name
  };

  # Shell (login shell must be registered at the system level)
  programs.zsh.enable = true;
  programs.zsh.enableGlobalCompInit = false;

  users.users.${user}.shell = pkgs.zsh;

  # Home Manager (per-user modules are wired in flake.nix)
  home-manager.useGlobalPkgs = true;
  home-manager.useUserPackages = true;
  home-manager.backupFileExtension = "backup";
  home-manager.extraSpecialArgs = { inherit unstable inputs; };
}
