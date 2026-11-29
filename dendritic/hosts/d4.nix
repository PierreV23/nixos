{ config, inputs, lib, ... }:
let
  flakeCfg = config.flake;
in
{
  flake.nixosConfigurations.d4 = inputs.nixpkgs-2605.lib.nixosSystem {
    specialArgs.secrets = import ../../vars/secrets.nix { inherit lib; };
    modules = [
      inputs.disko.nixosModules.disko
      ../../hosts/d4/disk-config.nix
      ../../hosts/d4/base.nix
      ../../hosts/d4/hardware-configuration.nix
      flakeCfg.modules.nixos.memory
      flakeCfg.modules.nixos.auto-cleanup
      flakeCfg.modules.nixos.cl_packages
      flakeCfg.modules.nixos.ssh-server
    ];
  };
}
