{ lib
, stdenv
, cmake
, ninja
, pkg-config
, makeWrapper
, qt6
, kdePackages
, wayland
, quickshell
, python3
, glib
, gobject-introspection
, xkeyboard_config
, tzdata
, systemd
, networkmanager
, iw
, bluez
, brightnessctl
, ddcutil
, pulseaudio
, fastfetch
, zenity
, wl-clipboard
, coreutils
, gnugrep
, util-linux
, niri
, vicinae
, glibc
}:

let
  pythonEnv = python3.withPackages (ps: [
    ps.pyqt6
    ps.pygobject3
  ]);

  runtimePath = lib.makeBinPath [
    pythonEnv
    quickshell
    niri
    vicinae
    networkmanager
    iw
    bluez
    brightnessctl
    ddcutil
    pulseaudio
    fastfetch
    zenity
    wl-clipboard
    systemd
    coreutils
    gnugrep
    util-linux
    glibc.bin
  ];

  giTypelibPath = lib.makeSearchPath "lib/girepository-1.0" [
    glib.out
    gobject-introspection
  ];
in
stdenv.mkDerivation {
  pname = "pond-interface";
  version = "0-unstable-2026-11-14";

  src = lib.cleanSource ./..;

  nativeBuildInputs = [
    cmake
    ninja
    pkg-config
    makeWrapper
  ];

  buildInputs = [
    qt6.qtbase
    qt6.qtdeclarative
    qt6.qtwayland
    qt6.qtsvg
    kdePackages.networkmanager-qt
    wayland
  ];

  # We run cmake manually for both root Pond.System and screenshot/native,
  # and wrap only $out/bin/qs using upstream quickshell's already-wrapped binary.
  dontUseCmakeConfigure = true;
  dontWrapQtApps = true;

  postPatch = ''
    substituteInPlace shell/settings/system/control.py \
      --replace-fail "/usr/share/X11/xkb/rules/" "${xkeyboard_config}/share/X11/xkb/rules/" \
      --replace-fail "/usr/share/zoneinfo/zone.tab" "${tzdata}/share/zoneinfo/zone.tab" \
      --replace-fail "'/usr/bin/timedatectl'" "'${systemd}/bin/timedatectl'"

    substituteInPlace shell/wifi/State.qml \
      --replace-fail "/usr/bin/nmcli" "${networkmanager}/bin/nmcli" \
      --replace-fail "/usr/bin/iw" "${iw}/bin/iw"

    substituteInPlace lockscreen/session/SessionInfo.qml \
      --replace-fail "/usr/bin/id" "${coreutils}/bin/id" \
      --replace-fail "/usr/bin/getent" "${glibc.bin}/bin/getent"

    substituteInPlace lockscreen/session/Shell.qml \
      --replace-fail "/usr/bin/systemctl" "${systemd}/bin/systemctl"
  '';

  buildPhase = ''
    runHook preBuild

    cmake -B build-system -S . -G Ninja \
      -DCMAKE_BUILD_TYPE=Release \
      -DCMAKE_BUILD_WITH_INSTALL_RPATH=ON \
      -DCMAKE_INSTALL_RPATH='$ORIGIN' \
      -DCMAKE_INSTALL_RPATH_USE_LINK_PATH=ON
    cmake --build build-system

    cmake -B build-screenshot -S screenshot/native -G Ninja \
      -DCMAKE_BUILD_TYPE=Release \
      -DCMAKE_INSTALL_PREFIX="$out" \
      -DCMAKE_INSTALL_RPATH='$ORIGIN' \
      -DCMAKE_INSTALL_RPATH_USE_LINK_PATH=ON
    cmake --build build-screenshot

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    local qmlDir="$out/lib/qt6/qml/Pond"
    local shareDir="$out/share/pond-interface"

    # 1. C++ QML modules
    install -Dm755 build-system/*.so build-system/Pond/System/*.so -t "$qmlDir/System"
    install -Dm644 build-system/Pond/System/qmldir \
      build-system/Pond/System/pond_system.qmltypes \
      -t "$qmlDir/System"

    cmake --install build-screenshot

    # 2. Pure QML modules
    mkdir -p "$qmlDir/Wallpaper" "$qmlDir/Daylight" "$qmlDir/Screenshot"
    cp -r wallpaper/desktop/* "$qmlDir/Wallpaper/"
    cp -r wallpaper/daylight/* "$qmlDir/Daylight/"
    cp -r screenshot/qmldir screenshot/*.qml screenshot/*.py screenshot/assets "$qmlDir/Screenshot/"

    # 3. Runtime shell, lockscreen, wallpaper, screenshot, and default configs
    mkdir -p "$shareDir" "$out/share/applications" "$out/etc/xdg/quickshell"
    cp -r shell lockscreen wallpaper config "$shareDir/"
    mkdir -p "$shareDir/screenshot"
    cp -r screenshot/qmldir screenshot/*.qml screenshot/*.py screenshot/assets "$shareDir/screenshot/"

    # Patch install-prefix paths after $out is known
    substituteInPlace "$shareDir/shell/shell.qml" \
      --replace-fail "qs -p /usr/share/pond-interface/lockscreen" "$out/bin/qs -p $shareDir/lockscreen"

    substituteInPlace "$shareDir/shell/settings/session.py" \
      --replace-fail "Path('/usr/share/pond-interface/lockscreen')" "Path('$shareDir/lockscreen')" \
      --replace-fail "['qs'," "['$out/bin/qs',"

    substituteInPlace "$shareDir/lockscreen/greeter/sddm.conf" \
      --replace-fail "/usr/bin/niri" "${niri}/bin/niri" \
      --replace-fail "/usr/share/pond-interface/lockscreen" "$shareDir/lockscreen"

    substituteInPlace "$shareDir/config/niri/shell/config.kdl" \
      --replace-fail 'spawn-sh-at-startup "qs -c pond-shell"' "spawn-sh-at-startup \"$out/bin/qs -c pond-shell\"" \
      --replace-fail 'spawn "qs"' "spawn \"$out/bin/qs\"" \
      --replace-fail "/usr/bin/qs" "$out/bin/qs" \
      --replace-fail "/usr/share/pond-interface/lockscreen" "$shareDir/lockscreen" \
      --replace-fail "/usr/bin/vicinae" "${vicinae}/bin/vicinae"

    substituteInPlace "$shareDir/config/niri/cfg/keybinds.kdl" \
      --replace-fail 'spawn "qs"' "spawn \"$out/bin/qs\"" \
      --replace-fail "/usr/bin/qs" "$out/bin/qs" \
      --replace-fail "/usr/share/pond-interface/lockscreen" "$shareDir/lockscreen" \
      --replace-fail "/usr/bin/vicinae" "${vicinae}/bin/vicinae"

    cp config/applications/pond-manual.desktop "$out/share/applications/pond-manual.desktop"
    substituteInPlace "$out/share/applications/pond-manual.desktop" \
      --replace-fail "Exec=qs " "Exec=$out/bin/qs " \
      --replace-fail "/usr/share/pond-interface" "$shareDir"

    # Also expose pond-shell under etc/xdg/quickshell and wrapped qs binary
    ln -s "$shareDir/shell" "$out/etc/xdg/quickshell/pond-shell"

    makeWrapper "${quickshell}/bin/qs" "$out/bin/qs" \
      --prefix QML_IMPORT_PATH : "$out/lib/qt6/qml" \
      --prefix QML2_IMPORT_PATH : "$out/lib/qt6/qml" \
      --prefix GI_TYPELIB_PATH : "${giTypelibPath}" \
      --prefix PATH : "$out/bin:${runtimePath}"

    runHook postInstall
  '';

  meta = with lib; {
    description = "Pond desktop shell, lockscreen, wallpaper, and Niri environment";
    homepage = "https://github.com/bflycomputer/pond-interface";
    license = licenses.gpl3Plus;
    platforms = platforms.linux;
    mainProgram = "qs";
  };
}
