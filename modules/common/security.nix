{ pkgs, ... }:

{
  # Explicit firewall enforcement
  networking.firewall = {
    enable = true;
    logRefusedConnections = false;
  };

  # Kernel & network stack hardening (compatible with Docker, gdb/strace, and Wayland)
  boot.kernel.sysctl = {
    # Restrict kernel pointer & dmesg visibility to root
    "kernel.kptr_restrict" = 2;
    "kernel.dmesg_restrict" = 1;

    # Harden BPF JIT & restrict cross-process ptrace snooping (child processes still work)
    "net.core.bpf_jit_harden" = 2;
    "kernel.yama.ptrace_scope" = 1;

    # Network stack protections (anti-spoofing, SYN flood & ICMP redirect hardening)
    "net.ipv4.conf.all.rp_filter" = 1;
    "net.ipv4.conf.default.rp_filter" = 1;
    "net.ipv4.tcp_syncookies" = 1;
    "net.ipv4.conf.all.accept_redirects" = 0;
    "net.ipv4.conf.default.accept_redirects" = 0;
    "net.ipv6.conf.all.accept_redirects" = 0;
    "net.ipv6.conf.default.accept_redirects" = 0;
    "net.ipv4.conf.all.send_redirects" = 0;
    "net.ipv4.conf.default.send_redirects" = 0;
    "net.ipv4.icmp_echo_ignore_broadcasts" = 1;
  };

  # Enforce strict permissions on persisted password hashes on every boot
  systemd.tmpfiles.rules = [
    "d /persist/passwords 0700 root root -"
    "z /persist/passwords/* 0600 root root -"
  ];

  # On-demand Linux hardening & Nixpkgs CVE audit tools
  environment.systemPackages = with pkgs; [
    lynis
    vulnix
  ];
}
