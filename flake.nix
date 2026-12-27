{
  description = "Godzilla microservice playground";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";

  outputs =
    { nixpkgs, ... }:
    let
      forAllSystems =
        f:
        nixpkgs.lib.genAttrs [ "aarch64-darwin" "x86_64-linux" ] (
          system: f nixpkgs.legacyPackages.${system}
        );
    in
    {
      devShells = forAllSystems (pkgs: {
        default = pkgs.mkShell {
          packages = with pkgs; [
            dig
            gitleaks
            go
            golangci-lint
            hadolint
            just
            kubeconform
            kubectl
            kustomize
            luajitPackages.busted
            luajitPackages.luacheck
            minikube
            nixfmt
            nodejs_26
            opentofu
            prek
            protobuf
            protoc-gen-go
            protoc-gen-go-grpc
            ruby_4_0
            ruff
            shellcheck
            shfmt
            stylua
            tflint
            trivy
            typos
            uv
            yamllint
          ];
        };
      });
    };
}
