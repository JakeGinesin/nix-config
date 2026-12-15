{
  config,
  pkgs,
  lib,
  ...
}: {
  # import system, hardware config, and home manager
  imports = [
    ./hardware-configuration.nix
    ../../system/system.nix
    ../meta.nix
    ../../extras/ssh.nix
    ../../extras/ai.nix
  ];

  config = {
    networking.hostName = "tow"; # Define your hostname.
    res = "1920x1080";

    home-manager = {
      useGlobalPkgs = true;
      useUserPackages = true;
      backupFileExtension = "backup";
      users.synchronous.imports = [../../home/home.nix];
    };

    driver-main = true;

    ai.client = {
      enable = true;
      host = "100.74.123.109";
      model = "qwen3.8-flash-next:ud-iq4_xs";
      llms = ["qwen3.8-flash-next"];
    };

    ai.coding = {
      enable = true;
      model = "qwen3.8-flash-next:ud-iq4_xs";
      memoryMax = "90%";
      cpuQuota = null;
    };

    boot.loader.efi.canTouchEfiVariables = true;
    boot.loader.efi.efiSysMountPoint = "/boot";
    services.logind.lidSwitchExternalPower = "ignore";
    boot.loader.systemd-boot.enable = true;

    age.secrets.restic-password = {
      file = ../../secrets/restic-password.age;
      owner = "synchronous";
      mode = "0400";
    };
  };
}
