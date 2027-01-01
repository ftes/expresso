{
  description = "Elixir";

  inputs.flake-utils.url = "github:numtide/flake-utils";
  # A release of the channel nixpkgs-unstable, nixpkgs-27.05pre1144026, of
  # 2026-12-17. It gives Erlang/OTP 29.2, Elixir 1.20.5, Node 24.22.3 and Zig
  # 0.16.0. docs/development/toolchain.md tells how to move the pin.
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/1e69be93f90631933f1b6cb823bc985c152d2575";

  outputs = { self, nixpkgs, flake-utils }@inputs:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = import nixpkgs {
          inherit system;
          config = { allowUnfree = true; };
        };
      in { devShell = import ./shell.nix { inherit pkgs nixpkgs; }; });
}
