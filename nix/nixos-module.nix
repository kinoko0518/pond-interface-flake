{ config, lib, pkgs, ... }:

let
  cfg = config.programs.pond-interface;
  pondGoogleFonts = pkgs.google-fonts.override {
    fonts = [
      "Onest"
      "AdventPro"
      "Newsreader"
    ];
  };
  pondFontconfig = pkgs.writeTextDir "etc/fonts/conf.d/45-pond-fonts.conf" ''
    <?xml version="1.0"?>
    <!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
    <fontconfig>
      <!-- Fallback for proprietary "Pond Gramercy" display font (preferring real install if present) -->
      <match target="pattern">
        <test qual="any" name="family">
          <string>Pond Gramercy</string>
        </test>
        <edit name="family" mode="append" binding="strong">
          <string>Newsreader</string>
        </edit>
      </match>
    </fontconfig>
  '';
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
      pondGoogleFonts
      pkgs.ibm-plex
      pkgs.jetbrains-mono
    ];

    fonts.fontconfig.confPackages = [
      pondFontconfig
    ];

    # Needed for DDC/CI external monitor brightness in Pond Appearance settings
    hardware.i2c.enable = lib.mkDefault true;

    # Needed by Pond battery/power profiles and NetworkManager UI
    services.upower.enable = lib.mkDefault true;
    networking.networkmanager.enable = lib.mkDefault true;
  };
}
