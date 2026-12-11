# Weekly prune of Cargo build output. Cargo never deletes old artifacts, so
# target/ grows with every feature, flag and toolchain combination it builds
# (nous-rs reached 66 GB). cargo-sweep removes anything not used in the last
# day, keeping what current builds use. Run now with:
#   systemctl --user start cargo-sweep
{ config, pkgs, ... }:
let
  home = config.home.homeDirectory;
  sweep = pkgs.writeShellApplication {
    name = "cargo-sweep-repos";
    # bash: Hermit's bin/ shims run under /bin/bash, which envfs resolves from PATH.
    runtimeInputs = [ pkgs.cargo-sweep pkgs.bash pkgs.coreutils ];
    text = ''
      shopt -s nullglob
      for dir in "${home}/repositories/nous-rs" "${home}"/worktrees/nous-rs-agent-*; do
        [ -f "$dir/Cargo.toml" ] || continue
        echo "Sweeping $dir"
        # Run from the repo so cargo metadata picks up its rust-toolchain.toml,
        # with the repo's Hermit cargo, as AGENTS.md requires.
        (cd "$dir" && PATH="$dir/bin:$PATH" cargo-sweep sweep --time 1 .) ||
          echo "Sweep failed for $dir" >&2
      done
    '';
  };
in
{
  home.packages = [ pkgs.cargo-sweep ];

  systemd.user.services.cargo-sweep = {
    Unit.Description = "Prune unused Cargo build artifacts";
    Service = {
      Type = "oneshot";
      ExecStart = "${sweep}/bin/cargo-sweep-repos";
      Nice = 19;
      IOSchedulingClass = "idle";
    };
  };

  systemd.user.timers.cargo-sweep = {
    Unit.Description = "Weekly prune of unused Cargo build artifacts";
    Timer = {
      OnCalendar = "weekly";
      # WSL is often off at the scheduled time; run at next start instead.
      Persistent = true;
    };
    Install.WantedBy = [ "timers.target" ];
  };
}
