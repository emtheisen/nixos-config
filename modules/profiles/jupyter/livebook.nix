{
  pkgs,
  lib,
  mkWebapp,
}:

let
  livebookIcon = pkgs.runCommand "livebook-icon" { } ''
    mkdir -p $out/share/icons/hicolor/scalable/apps
    cat > $out/share/icons/hicolor/scalable/apps/livebook.svg << 'EOF'
    <svg xmlns="${"http://www." + "w3.org/2000/svg"}" viewBox="0 0 128 128">
      <rect width="128" height="128" rx="28" fill="#1e293b"/>
      <path d="M40 28h36c13.255 0 24 10.745 24 24v24c0 13.255-10.745 24-24 24H40V28z" fill="#3b82f6"/>
      <path d="M40 28h16v72H40V28z" fill="#ec4899"/>
      <circle cx="72" cy="64" r="10" fill="#ffffff"/>
    </svg>
    EOF
  '';

  app = mkWebapp {
    name = "livebook";
    binName = "livebook-open";
    desktopName = "Livebook";
    genericName = "Elixir & Erlang Interactive Notebook";
    comment = "Interactive code notebook IDE for Elixir, Erlang, and Python";
    processPattern = "\\.livebook-wrapped|beam\\.smp.*livebook";
    urlRegex = "https?://[^[:space:]]+";
    startCmd = "${pkgs.livebook}/bin/livebook start";
    extraEnv = ''
      export PATH="${
        lib.makeBinPath [
          pkgs.livebook
          pkgs.erlang
          pkgs.elixir
          pkgs.xdg-utils
          pkgs.gnugrep
        ]
      }:$PATH"
    '';
    preStart = ''
      epmd -daemon || true
    '';
  };
in
{
  packages = [
    pkgs.livebook
    livebookIcon
    app.launcher
    app.desktopItem
  ];
}
