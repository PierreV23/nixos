{ secrets, ... }:
{
  networking.hostName = "d4";
  system.stateVersion = "26.05";

  nixpkgs.hostPlatform = "x86_64-linux";

  networking.useNetworkd = true;
  systemd.network.networks."10-wan" = {
    matchConfig.Name = "en*";
    address = [ "${secrets.d4.ip}/24" ];
    routes = [
      { Gateway = secrets.d4.gateway; GatewayOnLink = true; }
    ];
  };

  swapDevices = [ { device = "/var/lib/swapfile"; size = 2048; } ];

  services.openssh.enable = true;

  users.users.root.openssh.authorizedKeys.keys = [
    secrets.ssh.r7game-wsl.nixos.public_key
    secrets.ssh.e14g7.public_key
  ];
}
