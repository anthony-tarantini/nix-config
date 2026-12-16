# Buzz desktop app (team chat + AI agents), from Block's release AppImage.
# Not in nixpkgs. To update: bump `version`, then set `hash` from
#   nix hash convert --hash-algo sha256 --to sri <sha256 from the release's SHA256SUMS>
# Buzz's built-in updater can't replace a store path; update here instead.
# Its identity key lives in the Secret Service (gnome-keyring, enabled by
# programs.geary in hosts/common.nix).
{ pkgs, ... }:
let
  pname = "buzz";
  version = "1.0.19";
  src = pkgs.fetchurl {
    url = "https://github.com/block/buzz-app/releases/download/v${version}/Buzz_${version}_x86_64.AppImage";
    hash = "sha256-4ykjVT3syEk4M7IO6bxN3JkwdtmD1n17SBGImKDvuUQ=";
  };
  contents = pkgs.appimageTools.extract { inherit pname version src; };

  buzz = pkgs.appimageTools.wrapType2 {
    inherit pname version src;
    # libsecret: keyring access. The rest are needed by the AppImage's bundled
    # Ubuntu WebKit libraries but not bundled, nor in appimageTools' default env.
    extraPkgs = p: [
      p.libsecret
      p.elfutils # libelf.so.1
      p.libffi # libffi.so.8
      p.zstd # libzstd.so.1
      p.gst_all_1.gst-plugins-good # autoaudiosink (autodetect), pulsesink for WSLg audio
    ];

    # Inside the app's FHS environment:
    # - GStreamer must be pointed at the FHS plugin dir, or WebKit finds no
    #   appsink/autoaudiosink and its web process breaks (blank window). Not via
    #   GST_PLUGIN_SYSTEM_PATH_1_0: AppRun.wrapped prepends the bundle's empty
    #   plugin dir to it and Buzz's usr/bin/Buzz shim then unsets the whole
    #   variable, leaving only nixpkgs gstreamer's built-in dir (2 core plugins).
    #   Neither touches GST_PLUGIN_PATH_1_0, which is scanned in addition.
    # - Don't set WEBKIT_DISABLE_DMABUF_RENDERER. In the bundled WebKitGTK 2.52
    #   it leaves the GTK view with no accelerated backing store, and the first
    #   page that enters compositing mode (e.g. "join with an invite link")
    #   segfaults in AcceleratedBackingStore::update.
    profile = ''
      export GST_PLUGIN_PATH_1_0=/usr/lib64/gstreamer-1.0
    '';

    # The app links its bundled CLI to ~/.local/bin/buzz on every start, which
    # would shadow a `buzz` launcher, so `buzz` is left to the CLI. The app runs
    # in the foreground as `buzz-desktop-fg`; `buzz-desktop` (below) detaches it.
    # Start-menu entry (WSLg) and the buzz:// handler for invite links.
    extraInstallCommands = ''
      mv $out/bin/buzz $out/bin/buzz-desktop-fg
      install -Dm444 "${contents}/Buzz Foundation.desktop" $out/share/applications/buzz.desktop
      substituteInPlace $out/share/applications/buzz.desktop \
        --replace-fail 'Exec=Buzz' 'Exec=buzz-desktop %u' \
        --replace-fail 'Name=Buzz Foundation' 'Name=Buzz'
      cp -r ${contents}/usr/share/icons $out/share/
    '';
  };

  # Starts Buzz detached from the terminal, logging to
  # ~/.local/state/buzz/buzz-desktop.log (the previous run's log is kept as .1).
  # If Buzz is already running, a second launch (e.g. an invite link) appends.
  launcher = pkgs.writeShellApplication {
    name = "buzz-desktop";
    runtimeInputs = [ pkgs.coreutils pkgs.util-linux pkgs.procps ];
    text = ''
      log_dir="''${XDG_STATE_HOME:-$HOME/.local/state}/buzz"
      log="$log_dir/buzz-desktop.log"
      mkdir -p "$log_dir"
      if ! pgrep -u "$(id -u)" -f 'Buzz\.bin' >/dev/null && [ -f "$log" ]; then
        mv -f "$log" "$log.1"
      fi
      echo "=== $(date -Is) buzz-desktop $*" >>"$log"
      setsid -f ${buzz}/bin/buzz-desktop-fg "$@" >>"$log" 2>&1 </dev/null
      echo "Buzz started in the background. Log: $log"
    '';
  };
in
{
  home.packages = [ buzz launcher ];
  programs.zsh.shellAliases.buzzd = "buzz-desktop";
}
