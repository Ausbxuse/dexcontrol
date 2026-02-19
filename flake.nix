{
  description = "dexcontrol dev env (nix + uv)";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs = { self, nixpkgs }:
    let
      systems = [ "x86_64-linux" "aarch64-linux" ];
      forAllSystems = f: builtins.listToAttrs (map (system: {
        name = system;
        value = f system;
      }) systems);
    in
      {
      apps = forAllSystems (system:
        let
          pkgs = import nixpkgs { inherit system; };
          setup = pkgs.writeShellApplication {
            name = "setup-uv-cache";
            text = ''
        set -euo pipefail

        groupadd -f uvcache
        usermod -aG uvcache zhenyu || true
        usermod -aG uvcache dexmate || true

        mkdir -p /var/cache/uv
        chgrp -R uvcache /var/cache/uv

        find /var/cache/uv -type d -exec chmod 2775 {} +
        find /var/cache/uv -type f -exec chmod 664 {} +

        setfacl -R -m g:uvcache:rwx /var/cache/uv
        setfacl -R -d -m g:uvcache:rwx /var/cache/uv

        echo "OK: /var/cache/uv ready. Re-login so group membership takes effect."
        '';
        };
        in {
        setup-uv-cache = { type = "app"; program = "${setup}/bin/setup-uv-cache"; };
        }
        );

      devShells = forAllSystems (system:
        let
          pkgs = import nixpkgs {
            inherit system;
            config.allowUnfree = true;
          };

          python = pkgs.python312;
          dex = pkgs.writeShellApplication {
            name = "dex";
            runtimeInputs = [
              pkgs.uv
            ];
            checkPhase = "true";
            text = ''
              set -euo pipefail

              REPO="$(pwd)"
              LOCK="$HOME/.local/state/dexmate.control.lock"

              exec flock -n "$LOCK" \
                sudo -iu dexmate env \
                  LD_LIBRARY_PATH="$LD_LIBRARY_PATH" \
                  UV_PYTHON="$UV_PYTHON" \
                  UV_CACHE_DIR=/var/cache/uv \
                bash -lic "cd $REPO && exec uv run --frozen --extra example -- \$@" -- "$@"
            '';
          };
        in
        {
          default = pkgs.mkShell {
            packages = [
              pkgs.uv
              pkgs.just
              dex
              # python
            ];
            LD_LIBRARY_PATH = pkgs.lib.makeLibraryPath [
              pkgs.stdenv.cc.cc.lib
              pkgs.zlib
              pkgs.openssl
            ];

            UV_PYTHON = "${python}/bin/python";
            UV_CACHE_DIR = "/var/cache/uv";
            shellHook = ''
              echo "Entered nix devShell: uv=$(uv --version) python=$(${python}/bin/python --version)"
              echo "dexctl=$(command -v dexctl)"
            '';
          };
        });
    };
}
