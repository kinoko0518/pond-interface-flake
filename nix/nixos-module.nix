{ config, lib, pkgs, ... }:

let
  cfg = config.programs.pond-interface;
  onestFont = pkgs.google-fonts.override { fonts = [ "Onest" ]; };
in
{
  options.programs.pond-interface = {
    enable = lib.mkEnableOption "Pond desktop shell and Niri environment";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.pond-interface;
      description = "The pond-interface package to install.";
    };
  };

  config = lib.mkIf cfg.enable {
    programs.niri = {
      enable = true;
      useNautilus = lib.mkDefault false;
    };

    environment.systemPackages = [
      cfg.package
      pkgs.vicinae
      pkgs.capitaine-cursors
      pkgs.xwayland-satellite
      pkgs.ddcutil
      pkgs.brightnessctl
      pkgs.wl-clipboard
      pkgs.fastfetch
      pkgs.zenity
      pkgs.iw
    ];

    fonts.packages = [
      onestFont
      pkgs.ibm-plex
    ];

    # Needed for DDC/CI external monitor brightness in Pond Appearance settings
    hardware.i2c.enable = lib.mkDefault true;

    # Needed by Pond battery/power profiles and NetworkManager UI
    services.upower.enable = lib.mkDefault true;
    networking.networkmanager.enable = lib.mkDefault true;
  };
}
