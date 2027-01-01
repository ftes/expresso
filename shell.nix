{ pkgs ? import <nixpkgs> { }, nixpkgs ? <nixpkgs> }:
let
  inherit (pkgs.lib) optional;
  beam = pkgs.beam.packages.erlang_29;
  erlang = pkgs.beam.interpreters.erlang_29;
  elixir = beam.elixir_1_20;
  # The default language server uses a different Elixir.
  elixir-ls = beam.elixir-ls.override { inherit elixir; };
  # Zigler needs this Zig to compile the NIF of tools/. Keep it in step with
  # .tool-versions.
  zig = pkgs.zig_0_16;

in pkgs.mkShell rec {
  name = "Elixir";
  # graphviz gives `dot` to the tests with the tag `:graphviz`, and d2 gives
  # `d2` to the tests with the tag `:d2`.
  buildInputs = with pkgs;
    [ rebar rebar3 erlang elixir elixir-ls nodejs_24 zig graphviz d2 ]
    ++ optional stdenv.hostPlatform.isLinux inotify-tools;

  shellHook = ''
    # this allows mix to work on the local directory
    mkdir -p .nix-mix
    mkdir -p .nix-hex
    export MIX_HOME=$PWD/.nix-mix
    export HEX_HOME=$PWD/.nix-hex
    export PATH=$MIX_HOME/bin:$PATH
    export PATH=$HEX_HOME/bin:$PATH
    export LANG=en_US.UTF-8
    export ERL_AFLAGS="-kernel shell_history enabled"
    export ERL_LIBS=""
  '';
}
