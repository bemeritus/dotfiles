# Docker: daemon, CLI plugins and the tooling around containers.
# Imported by ./configuration.nix, so every host gets it. GPU passthrough
# for the laptop's NVIDIA card lives in ../hosts/laptop/default.nix.
{pkgs, ...}: {
  virtualisation.docker = {
    enable = true;
    # Weekly cleanup of stopped containers, dangling images and unused
    # networks. Named volumes are never touched.
    autoPrune = {
      enable = true;
      dates = "weekly";
      flags = ["--filter=until=168h"];
    };

    daemon.settings = {
      features.buildkit = true;
      # Keep container logs from filling the disk.
      log-driver = "json-file";
      log-opts = {
        max-size = "10m";
        max-file = "3";
      };
    };
  };

  # Run docker without sudo. Note: the docker group is root-equivalent.
  users.users.bemeritus.extraGroups = ["docker"];

  environment.systemPackages = with pkgs; [
    # CLI plugins and helpers
    docker-compose # `docker compose` / `docker-compose`
    docker-buildx # `docker buildx` (multi-platform builds)
    docker-credential-helpers # store registry logins in the GNOME keyring

    # TUIs / inspection
    lazydocker # full TUI for containers, images, volumes, logs
    oxker # lightweight container TUI
    ctop # top-like view of container resources
    dive # explore image layers and wasted space

    # Images and registries
    skopeo # copy/inspect images between registries without pulling
    crane # low-level registry operations
    regctl # registry client (tags, manifests, digests)
    docker-slim # shrink images

    # Linting and security
    hadolint # Dockerfile linter
    trivy # vulnerability scanner for images and filesystems

    # Editor language servers (Dockerfile, compose.yaml)
    dockerfile-language-server
    docker-compose-language-service
  ];

  # Multi-arch builds (e.g. `docker buildx build --platform linux/arm64`).
  boot.binfmt.emulatedSystems = ["aarch64-linux"];
}
