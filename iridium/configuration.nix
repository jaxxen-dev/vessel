/* SPDX-License-Identifier: MIT
 * Copyright (C) 2026 Jaxxen
 */

{
  config,
  lib,
  pkgs,
  ...
}:
{
  nix.settings = {
    auto-optimise-store = true;
    allowed-users = [ "jaxxen" ];
    experimental-features = [
      "nix-command"
      "flakes"
    ];
    use-xdg-base-directories = true;
  };
  nixpkgs.config = {
    allowUnfreePredicate = pkg: builtins.elem (lib.getName pkg) [
      "epic-games-launcher"
      "epic-games-launcher-unwrapped"
      "google-chrome"
      "nvidia-persistenced"
      "nvidia-settings"
      "nvidia-x11"
      "steam"
      "steam-original"
      "steam-run"
      "steam-unwrapped"
      "claude"
    ];
  };
  system.stateVersion = "26.05";
  boot = {
    kernelPackages = pkgs.linuxPackages_zen;
    kernelParams = [
      "threadirqs"
      "slab_nomerge"
      "page_alloc.shuffle=1"
      "randomize_kstack_offset=on"
      "debugfs=off"
    ];
    kernel.sysctl = {
      "fs.file-max" = 524288;
      "vm.max_map_count" = 1048576;
      "vm.page-cluster" = 0;
      "vm.swappiness" = 100;
      "vm.watermark_scale_factor" = 150;
      "kernel.kptr_restrict" = 2;
      "kernel.dmesg_restrict" = 1;
      "net.core.bpf_jit_harden" = 2;
      "kernel.unprivileged_bpf_disabled" = 1;
      "net.ipv4.conf.all.rp_filter" = 1;
      "kernel.yama.ptrace_scope" = 2;
      "net.core.rmem_max" = 4194304;
      "net.core.wmem_max" = 4194304;
      "kernel.sysrq" = 0;
      "dev.tty.ldisc_autoload" = 0;
      "fs.suid_dumpable" = 0;
      "net.ipv4.tcp_rfc1337" = 1;
      "net.ipv4.conf.all.accept_redirects" = 0;
      "net.ipv4.conf.default.accept_redirects" = 0;
      "net.ipv4.conf.all.secure_redirects" = 0;
      "net.ipv4.conf.default.secure_redirects" = 0;
      "net.ipv4.conf.all.send_redirects" = 0;
      "net.ipv4.conf.default.send_redirects" = 0;
      "net.ipv6.conf.all.accept_redirects" = 0;
      "net.ipv6.conf.default.accept_redirects" = 0;
    };
    blacklistedKernelModules = [
      "dccp"
      "sctp"
      "rds"
      "tipc"
    ];
    lanzaboote = {
      enable = true;
      pkiBundle = "/var/lib/sbctl";
      configurationLimit = 4;
      autoGenerateKeys.enable = true;
      autoEnrollKeys = {
        enable = true;
        autoReboot = true;
      };
    };
    loader = {
      systemd-boot.editor = false;
      efi = {
        canTouchEfiVariables = true;
        efiSysMountPoint = "/boot";
      };
    };
    tmp.useTmpfs = true;
    initrd = {
      kernelModules = [
        "nvidia"
        "nvidia_drm"
        "nvidia_modeset"
        "nvidia_uvm"
      ];
      systemd = {
        tpm2.enable = false;
        services.rollback = {
          description = "Rollback @ subvolume";
          wantedBy = [ "initrd.target" ];
          requires = [ "dev-mapper-cryptroot.device" ];
          after = [ "dev-mapper-cryptroot.device" ];
          before = [ "sysroot.mount" ];
          unitConfig.DefaultDependencies = false;
          serviceConfig.Type = "oneshot";
          script = ''
            mkdir -p /mnt
            mount -t btrfs /dev/mapper/cryptroot /mnt
            btrfs subvolume delete -R /mnt/@
            btrfs subvolume snapshot /mnt/@blank /mnt/@
            btrfs subvolume delete -R /mnt/@home
            btrfs subvolume snapshot /mnt/@blank /mnt/@home
            btrfs subvolume delete -R /mnt/@var
            btrfs subvolume snapshot /mnt/@blank /mnt/@var
            umount /mnt
          '';
        };
      };
    };
  };
  eac = {
    enable = true;
    autoEnrollKeys = {
      enable = true;
      allowPcr7Change = true;
    };
  };
  fileSystems = {
    "/persist".neededForBoot = true;
    "/home".neededForBoot = true;
    "/var".neededForBoot = true;
  };
  zramSwap = {
    enable = true;
    algorithm = "zstd";
    memoryPercent = 75;
  };
  sops = {
    age.keyFile = "/persist/var/lib/sops-nix/iridium.txt";
    secrets.fido = {
      sopsFile = ../secrets/fido.yaml;
      owner = "root";
      group = "jaxxen";
      mode = "0440";
    };
    secrets.mullvad = {
      sopsFile = ../secrets/mullvad.yaml;
      key = "number";
      owner = "root";
      group = "root";
      mode = "0400";
    };
  };
  systemd = {
    coredump.settings.Coredump.Storage = "none";
    tpm2.enable = false;
    services = {
      mullvad-daemon = {
        environment = {
          MULLVAD_SETTINGS_DIR = "/var/lib/mullvad-vpn";
          MULLVAD_MANAGEMENT_SOCKET_GROUP = "jaxxen";
        };
        serviceConfig = {
          StateDirectory = "mullvad-vpn";
          StateDirectoryMode = "0700";
        };
      };
      mullvad-config = {
        description = "Mullvad VPN settings";
        wantedBy = [ "multi-user.target" ];
        wants = [ "network-online.target" ];
        requires = [ "mullvad-daemon.service" ];
        after = [
          "mullvad-daemon.service"
          "network-online.target"
        ];
        path = [ config.services.mullvad-vpn.package ];
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          CapabilityBoundingSet = "";
          NoNewPrivileges = true;
          RestrictAddressFamilies = "AF_UNIX";
          PrivateNetwork = true;
          PrivateTmp = true;
          PrivateDevices = true;
          DevicePolicy = "closed";
          ProtectSystem = "strict";
          ProtectHome = true;
          ProtectProc = "invisible";
          ProcSubset = "pid";
          ProtectKernelTunables = true;
          ProtectKernelModules = true;
          ProtectKernelLogs = true;
          ProtectControlGroups = true;
          ProtectClock = true;
          ProtectHostname = true;
          LockPersonality = true;
          MemoryDenyWriteExecute = true;
          RestrictNamespaces = true;
          RestrictRealtime = true;
          RestrictSUIDSGID = true;
          SystemCallArchitectures = "native";
          SystemCallFilter = [
            "@system-service"
            "~@privileged"
            "~@resources"
          ];
          UMask = "0077";
        };
        script = ''
          until mullvad status &>/dev/null; do sleep 1; done
          if mullvad account get 2>/dev/null | grep -qE '^(Not logged in|The current device has been revoked)'; then
            mullvad account login <${config.sops.secrets.mullvad.path} >/dev/null
          fi
          mullvad auto-connect set off
          mullvad relay set location us sjc
          mullvad relay set ownership owned
          mullvad tunnel set ipv6 on
          mullvad tunnel set daita on
          mullvad tunnel set quantum-resistant on
          mullvad tunnel set rotation-interval 24
          mullvad lan set allow
          mullvad dns set default
          mullvad beta-program set off
        '';
      };
    };
  };
  networking = {
    firewall.enable = true;
    hostName = "iridium";
    networkmanager = {
      enable = true;
      dns = lib.mkForce "none";
    };
  };
  time.timeZone = "America/Chicago";
  console.keyMap = "us";
  i18n.defaultLocale = "en_US.UTF-8";
  hardware = {
    nvidia = {
      open = true;
      modesetting.enable = true;
      powerManagement.enable = true;
      package = config.boot.kernelPackages.nvidiaPackages.latest;
    };
    graphics = {
      enable = true;
      enable32Bit = true;
      extraPackages = with pkgs; [
        nvidia-vaapi-driver
        vulkan-loader
        vulkan-validation-layers
      ];
    };
    bluetooth = {
      enable = true;
      powerOnBoot = false;
      settings = {
        General = {
          ControllerMode = "le";
          Privacy = "device";
        };
        LE = {
          MinConnectionInterval = 7;
          MaxConnectionInterval = 9;
          ConnectionLatency = 0;
        };
      };
    };
  };
  # powerManagement.cpuFreqGovernor = "performance";
  security = {
    pam = {
      services = {
        su.rootOK = lib.mkForce false;
        login.u2f.enable = true;
        sudo.u2f.enable = true;
        ly.u2f.enable = true;
        waylock.u2f.enable = true;
      };
      u2f = {
        enable = true;
        control = "sufficient";
        settings = {
          cue = true;
          cue_prompt = "pam: touch your key...";
          authfile = config.sops.secrets.fido.path;
        };
      };
    };
    protectKernelImage = true;
    # lockKernelModules = true; # incompatible with the current setup
    rtkit.enable = true;
    sudo-rs = {
      enable = true;
      execWheelOnly = true;
      wheelNeedsPassword = true;
    };
  };
  services = {
    displayManager.ly.enable = true;
    fstrim.enable = true;
    fwupd.enable = true;
    mullvad-vpn = {
      enable = true;
      enableExcludeWrapper = false;
    };
    pipewire = {
      enable = true;
      alsa = {
        enable = true;
        support32Bit = true;
      };
      extraConfig = {
        pipewire."10-sample-rates"."context.properties"."default.clock.allowed-rates" = [
          44100
          48000
          88200
          96000
          176400
          192000
        ];
        pipewire-pulse."10-latency"."pulse.properties" = {
          "pulse.default.req" = "256/48000";
          "pulse.min.quantum" = "128/48000";
        };
      };
      wireplumber.extraConfig = {
        "10-no-suspend"."monitor.alsa.rules" = [
          {
            matches = [
              { "node.name" = "~alsa_input.*"; }
              { "node.name" = "~alsa_output.*"; }
            ];
            actions.update-props."session.suspend-timeout-seconds" = 0;
          }
        ];
        "10-no-bluetooth-audio"."wireplumber.profiles".main."monitor.bluez" = "disabled";
      };
    };
    resolved = {
      enable = true;
      settings.Resolve = {
        DNS = [
          "1.1.1.1#cloudflare-dns.com"
          "1.0.0.1#cloudflare-dns.com"
          "2606:4700:4700::1111#cloudflare-dns.com"
          "2606:4700:4700::1001#cloudflare-dns.com"
        ];
        DNSOverTLS = "yes";
        DNSSEC = true;
        LLMNR = "no";
        MulticastDNS = "no";
      };
    };
    udisks2.enable = true;
    udev.extraRules = ''
      KERNEL=="nvidia_uvm", GROUP="jaxxen", MODE="0660"
      SUBSYSTEM=="drm", DRIVERS=="nvidia", TAG+="master-of-seat"
    '';
    xserver.videoDrivers = [ "nvidia" ];
  };
  environment = {
    binsh = "${pkgs.dash}/bin/dash";
    systemPackages = with pkgs; [
      age-plugin-fido2-rk
      alsa-utils
      qemu_kvm
      sbctl
    ];
    pathsToLink = [
      "/share/applications"
      "/share/xdg-desktop-portal"
    ];
    persistence."/persist" = {
      hideMounts = true;
      directories = [
        "/var/lib"
        "/var/log"
      ];
      files = [ "/etc/machine-id" ];
      users.jaxxen = {
        directories = [
          ".claude"
          ".local/share"
          "documents"
          "pictures"
          "projects"
        ];
        files = [
          ".ssh/id_ed25519_sk"
          ".ssh/known_hosts"
        ];
      };
    };
  };
  programs = {
    gamemode.enable = true;
    hyprland.enable = true;
    nh = {
      enable = true;
      flake = "/home/jaxxen/projects/vessel";
      clean = {
        enable = true;
        dates = "weekly";
        extraArgs = "--keep 4";
      };
    };
    steam.enable = true;
    yubikey-manager.enable = true;
    zsh.enable = true;
  };
  users = {
    mutableUsers = false;
    allowNoPasswordLogin = true;
    users = {
      root.hashedPassword = "!";
      jaxxen = {
        isNormalUser = true;
        hashedPassword = "!";
        shell = pkgs.zsh;
        group = "jaxxen";
        extraGroups = [
          "wheel"
          "networkmanager"
          "kvm"
        ];
      };
    };
    groups.jaxxen = {};
  };
}
