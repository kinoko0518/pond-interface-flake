{ config, lib, pkgs, ... }:

let
  cfg = config.programs.pond-interface;
  pondCfgDir = "${cfg.package}/share/pond-interface/config/niri";
  managedCfgFiles = [
    "animation.kdl"
    "autostart.kdl"
    "keybinds.kdl"
    "layout.kdl"
    "misc.kdl"
    "rules.kdl"
  ];
in
{
  options.programs.pond-interface = {
    enable = lib.mkEnableOption "Pond desktop shell Home Manager configuration";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.pond-interface;
      description = "The pond-interface package to use.";
    };

    niri = {
      seedWritableFiles = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = ''
          Seed writable ~/.config/niri/cfg/{input,display}.kdl on activation if missing,
          so Pond Settings can modify them at runtime.
        '';
      };

      inputSeedText = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Optional custom initial content for ~/.config/niri/cfg/input.kdl when seeded.";
      };

      displaySeedText = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Optional custom initial content for ~/.config/niri/cfg/display.kdl when seeded.";
      };

      extraCfgFiles = lib.mkOption {
        type = lib.types.attrsOf lib.types.str;
        default = { };
        description = "Declarative overrides for read-only ~/.config/niri/cfg/<name> files (e.g. keybinds.kdl, autostart.kdl, rules.kdl, misc.kdl).";
      };
    };
  };

  config = lib.mkIf cfg.enable {
    xdg.configFile =
      {
        "quickshell/pond-shell".source = "${cfg.package}/share/pond-interface/shell";
        "niri/config.kdl".source = "${pondCfgDir}/config.kdl";
        "niri/shell".source = "${pondCfgDir}/shell";
      }
      // lib.genAttrs (map (f: "niri/cfg/${f}") managedCfgFiles) (
        path:
        let
          name = lib.removePrefix "niri/cfg/" path;
        in
        if builtins.hasAttr name cfg.niri.extraCfgFiles then
          { text = cfg.niri.extraCfgFiles.${name}; }
        else
          { source = "${pondCfgDir}/cfg/${name}"; }
      );

    home.activation.pondSeedNiriWritable = lib.mkIf cfg.niri.seedWritableFiles (
      lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        cfgDir="${config.xdg.configHome}/niri/cfg"
        $DRY_RUN_CMD mkdir -p "$cfgDir"
        if [ ! -e "$cfgDir/input.kdl" ]; then
          ${
            if cfg.niri.inputSeedText != null then
              ''
                $DRY_RUN_CMD install -m 0644 ${pkgs.writeText "input.kdl" cfg.niri.inputSeedText} "$cfgDir/input.kdl"
              ''
            else
              ''
                $DRY_RUN_CMD install -m 0644 "${pondCfgDir}/cfg/input.kdl" "$cfgDir/input.kdl"
              ''
          }
        fi
        if [ ! -e "$cfgDir/display.kdl" ]; then
          ${
            if cfg.niri.displaySeedText != null then
              ''
                $DRY_RUN_CMD install -m 0644 ${pkgs.writeText "display.kdl" cfg.niri.displaySeedText} "$cfgDir/display.kdl"
              ''
            else
              ''
                $DRY_RUN_CMD install -m 0644 "${pondCfgDir}/cfg/display.kdl" "$cfgDir/display.kdl"
              ''
          }
        fi
      ''
    );

    systemd.user.services.vicinae = {
      Unit = {
        Description = "Vicinae Launcher Daemon";
        PartOf = [ "graphical-session.target" ];
        After = [ "graphical-session.target" ];
        ConditionEnvironment = "WAYLAND_DISPLAY";
      };
      Service = {
        ExecStart = "${pkgs.vicinae}/bin/vicinae server";
        Restart = "on-failure";
        RestartSec = 3;
      };
      Install = {
        WantedBy = [ "graphical-session.target" ];
      };
    };
  };
}
