{
  description = "git-ai - local-first AI code tracking and provenance for git repositories";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixpkgs-unstable";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs = { self, nixpkgs, flake-utils }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = import nixpkgs { inherit system; };
        lib = pkgs.lib;

        git-ai = pkgs.rustPlatform.buildRustPackage (finalAttrs: {
          pname = "git-ai";
          version = "1.6.3";

          src = pkgs.fetchFromGitHub {
            owner = "git-ai-project";
            repo = "git-ai";
            tag = "v${finalAttrs.version}";
            hash = "sha256-Qg6NKz3Oe0IcggS2D3BxLn/jwkNTYWTlcokMW8DawVg=";
          };

          # Pinned lockfile shipped alongside this flake so the build is
          # reproducible without fetching it out of band.
          cargoLock.lockFile = ./Cargo.lock;

          # Ship only the user-facing binary, not the test git-shim.
          cargoBuildFlags = [ "--bin" "git-ai" ];

          nativeBuildInputs = [
            pkgs.pkg-config
            pkgs.rustPlatform.bindgenHook # rusqlite builds bundled SQLite
          ];

          buildInputs = [
            pkgs.sqlite # headers for rusqlite's bundled build
            pkgs.openssl # ureq/native-tls -> openssl-sys
          ] ++ lib.optionals pkgs.stdenv.hostPlatform.isDarwin [
            pkgs.libiconv
            pkgs.apple-sdk
          ];

          # Link against the system OpenSSL instead of vendoring it (the
          # vendored path needs perl and is slower).
          OPENSSL_NO_VENDOR = "1";

          # The test suite needs git, a network, and submodule fixtures.
          doCheck = false;

          meta = {
            description = "Local-first AI code tracking and provenance for git repositories";
            homepage = "https://github.com/git-ai-project/git-ai";
            changelog = "https://github.com/git-ai-project/git-ai/releases/tag/v${finalAttrs.version}";
            license = lib.licenses.gpl3Plus;
            mainProgram = "git-ai";
            platforms = lib.platforms.unix;
          };
        });
      in
      {
        packages.default = git-ai;
        packages.git-ai = git-ai;

        apps.default = {
          type = "app";
          program = "${git-ai}/bin/git-ai";
        };
      })
    // {
      overlays.default = final: prev: {
        git-ai = self.packages.${prev.stdenv.hostPlatform.system}.git-ai;
      };
    };
}
