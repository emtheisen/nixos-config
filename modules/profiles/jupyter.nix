{ pkgs, lib, ... }:

let
  jupyterPython = pkgs.python3.withPackages (
    ps: with ps; [
      jupyterlab
      ipykernel
      ipywidgets
      numpy
      scipy
      matplotlib
      pandas
      sympy
    ]
  );

  rustJupyterKernel = pkgs.runCommand "rust-jupyter-kernel" { } ''
    mkdir -p $out/share/jupyter/kernels/rust
    cat > $out/share/jupyter/kernels/rust/kernel.json << EOF
    {
      "argv": [
        "/home/etheisen/.cargo/bin/evcxr_jupyter",
        "--control_file",
        "{connection_file}"
      ],
      "display_name": "Rust",
      "language": "rust",
      "interrupt_mode": "message"
    }
    EOF
  '';

  jupyterDesktop = lib.hiPrio (
    pkgs.makeDesktopItem {
      name = "jupyterlab";
      desktopName = "JupyterLab";
      genericName = "Interactive Notebook Environment";
      comment = "Browser-based interactive notebook IDE for Python, Rust, and Wolfram Language";
      exec = "kitty --title JupyterLab -o remember_window_size=no -o initial_window_width=120c -o initial_window_height=36c jupyter-lab %f";
      icon = "jupyterlab";
      terminal = false;
      mimeTypes = [ "application/x-ipynb+json" ];
      categories = [
        "Development"
        "Science"
        "Education"
      ];
    }
  );
in
{
  environment.sessionVariables = {
    JUPYTER_PATH = "/run/current-system/sw/share/jupyter";
  };

  environment.systemPackages = [
    jupyterPython
    rustJupyterKernel
    jupyterDesktop
  ];
}
