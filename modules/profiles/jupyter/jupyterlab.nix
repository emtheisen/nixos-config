{
  pkgs,
  jupyterPython,
  mkWebapp,
}:

let
  jupyterIcon = pkgs.runCommand "jupyter-icon" { } ''
    mkdir -p $out/share/icons/hicolor/scalable/apps
    cat > $out/share/icons/hicolor/scalable/apps/jupyterlab.svg << 'EOF'
    <svg xmlns="${"http://www." + "w3.org/2000/svg"}" viewBox="0 0 128 128">
      <rect width="128" height="128" rx="28" fill="#1a1b26"/>
      <path d="M26 52c10-20 66-20 76 0-12-10-64-10-76 0z" fill="#f37626"/>
      <path d="M26 76c10 20 66 20 76 0-12 10-64 10-76 0z" fill="#f37626"/>
      <circle cx="96" cy="30" r="7" fill="#7aa2f7"/>
      <circle cx="32" cy="98" r="9" fill="#f37626"/>
      <circle cx="28" cy="34" r="5" fill="#9ece6a"/>
    </svg>
    EOF
  '';

  app = mkWebapp {
    name = "jupyterlab";
    binName = "jupyter-open";
    desktopName = "JupyterLab";
    genericName = "Interactive Notebook Environment";
    comment = "Browser-based interactive notebook IDE for Python, Rust, C/C++, Go, Haskell, Lua, Bash, and Wolfram Language";
    processPattern = "\\.jupyter-lab-wrapped";
    urlRegex = "http://localhost:[0-9]+/lab\\?token=[a-zA-Z0-9]+";
    startCmd = "${jupyterPython}/bin/python3 -m jupyterlab --no-browser";
    mimeTypes = [ "application/x-ipynb+json" ];
    extraCleanup = ''
      for kpid in $(${pkgs.procps}/bin/pgrep -f "share/jupyter/runtime/kernel-" 2>/dev/null || true); do
        ${pkgs.procps}/bin/pkill -KILL -P "$kpid" 2>/dev/null || true
        kill -KILL "$kpid" 2>/dev/null || true
      done
    '';
  };
in
{
  packages = [
    jupyterIcon
    app.launcher
    app.desktopItem
  ];
}
