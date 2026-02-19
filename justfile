setup-uv-cache:
    sudo "$(command -v nix)" run \
        --extra-experimental-features "nix-command flakes" \
        .#setup-uv-cache
