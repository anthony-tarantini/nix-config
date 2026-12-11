# Buzz desktop app (team chat + AI agents), from Block's release AppImage.
# Not in nixpkgs. To update: bump `version`, then set `hash` from
#   nix hash convert --hash-algo sha256 --to sri <sha256 from the release's SHA256SUMS>
# Buzz's built-in updater can't replace a store path; update here instead.
# Its identity key lives in the Secret Service (gnome-keyring, enabled by
# programs.geary in hosts/common.nix).
{ pkgs, ... }:
let
  pname = "buzz";
  version = "1.0.15";
  src = pkgs.fetchurl {
    url = "https://github.com/block/buzz-app/releases/download/v${version}/Buzz_${version}_x86_64.AppImage";
    hash = "sha256-8zV1WjFqx7Z1lzH2evegl6cl2zNcOn8VfiIwbqj3a0U=";
  };
  contents = pkgs.appimageTools.extract { inherit pname version src; };

  buzz = pkgs.appimageTools.wrapType2 {
    inherit pname version src;
    extraPkgs = p: [ p.libsecret ];

    # Start-menu entry (WSLg) and the buzz:// handler for invite links
    extraInstallCommands = ''
      install -Dm444 "${contents}/Buzz Foundation.desktop" $out/share/applications/buzz.desktop
      substituteInPlace $out/share/applications/buzz.desktop \
        --replace-fail 'Exec=Buzz' 'Exec=buzz %u' \
        --replace-fail 'Name=Buzz Foundation' 'Name=Buzz'
      cp -r ${contents}/usr/share/icons $out/share/
    '';
  };
in
{
  home.packages = [ buzz ];
}
