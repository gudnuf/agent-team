{
  description = "A small reproducible Buzz, Hermes and LiteLLM agent team";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/624af665418d3c65d544145b4d34ad696439570e";
    litellm-nixpkgs.url = "github:NixOS/nixpkgs/f13cc2263db2091fb4650f8029eb334455cbde33";
    hermes.url = "github:NousResearch/hermes-agent/2e0157dd930767521e3f9ed1a7f61a7b59a0576d";
    buzz = {
      url = "github:block/buzz/75d38b6c2d5f357348288ded8c15aba15f765ea5";
      flake = false;
    };
  };

  outputs =
    inputs@{
      self,
      nixpkgs,
      litellm-nixpkgs,
      hermes,
      buzz,
      ...
    }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      forAll =
        f:
        nixpkgs.lib.genAttrs systems (
          system:
          f {
            inherit system;
            pkgs = import nixpkgs { inherit system; };
            litellm = litellm-nixpkgs.legacyPackages.${system}.litellm;
          }
        );
    in
    {
      formatter = forAll ({ pkgs, ... }: pkgs.nixfmt-tree);
      packages = forAll (
        {
          pkgs,
          system,
          litellm,
          ...
        }:
        let
          buzzPackage = pkgs.callPackage ./packages/buzz.nix { inherit buzz; };
          nipOa = pkgs.callPackage ./packages/nip-oa.nix { };
          demo =
            if system == "x86_64-linux" then
              pkgs.callPackage ./tests/demo.nix {
                agentTeamFlake = self;
                inherit buzzPackage litellm;
              }
            else
              null;
        in
        nixpkgs.lib.optionalAttrs (demo != null) {
          inherit buzzPackage;
          litellm = litellm;
          hermes = hermes.packages.${system}.default;
          demo = pkgs.writeShellApplication {
            name = "agent-team-demo";
            text = ''
              output="''${AGENT_TEAM_DEMO_OUTPUT:-$PWD/demo-output}"
              mkdir -p "$output"
              exec ${demo.driver}/bin/nixos-test-driver \
                -o "$output" "$@"
            '';
          };
          default = buzzPackage;
        }
        // {
          inherit buzzPackage litellm nipOa;
          hermes = hermes.packages.${system}.default;
          default = buzzPackage;
        }
      );

      nixosModules = {
        relay = ./modules/relay.nix;
        harness = ./modules/harness.nix;
        hermes = ./modules/hermes.nix;
        model-gateway = ./modules/model-gateway.nix;
        default = { pkgs, ... }: {
          imports = [
            ./modules/relay.nix
            ./modules/harness.nix
            ./modules/hermes.nix
            ./modules/model-gateway.nix
            hermes.nixosModules.default
          ];
          _module.args.agentTeam = {
            buzzPackage = self.packages.${pkgs.stdenv.hostPlatform.system}.buzzPackage;
            litellmPackage = litellm-nixpkgs.legacyPackages.${pkgs.stdenv.hostPlatform.system}.litellm;
            nipOaPackage = pkgs.callPackage ./packages/nip-oa.nix { };
          };
        };
      };

      nixosConfigurations.local-demo = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        modules = [
          "${nixpkgs}/nixos/modules/virtualisation/qemu-vm.nix"
          self.nixosModules.default
          ./examples/local.nix
          ./examples/demo-vm.nix
        ];
      };

      checks = forAll (
        { pkgs, litellm, ... }:
        {
          python =
            pkgs.runCommand "agent-team-python-check"
              {
                nativeBuildInputs = [
                  pkgs.python3
                  (pkgs.callPackage ./packages/nip-oa.nix { })
                ];
              }
              ''
                python3 -m unittest discover -v -s ${./tests} -p 'test_model_fixture.py'
                agent-team-nip-oa selftest
                touch $out
              '';
          evaluate =
            (nixpkgs.lib.nixosSystem {
              system = pkgs.system;
              modules = [
                "${nixpkgs}/nixos/modules/virtualisation/qemu-vm.nix"
                self.nixosModules.default
                ./examples/local.nix
                ./examples/demo-vm.nix
              ];
            }).config.system.build.toplevel;
        }
        // nixpkgs.lib.optionalAttrs (pkgs.system == "x86_64-linux") {
          demo = pkgs.callPackage ./tests/demo.nix {
            agentTeamFlake = self;
            buzzPackage = self.packages.${pkgs.system}.buzzPackage;
            inherit litellm;
          };
        }
      );
    };
}
