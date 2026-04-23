{
  description = "Desktop application for viewing hundreds of videos simultaneously";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs = { self, nixpkgs }:
    let
      supportedSystems = [ "x86_64-linux" "aarch64-linux" "x86_64-darwin" "aarch64-darwin" ];
      forAllSystems = nixpkgs.lib.genAttrs supportedSystems;
      pkgsFor = system: import nixpkgs { inherit system; };
    in {
      packages = forAllSystems (system:
        let
          pkgs = pkgsFor system;
        in rec {
          default = pkgs.buildNpmPackage rec {
            pname = "video-swarm";
            version = "0.5.2";
            src = ./.;

            npmDepsHash = "sha256-MO0WpcmuZ5L0iRKVGT+6+axxD6vqPmWnc5S7899+CqY=";

            # Electron downloads binary which fails in sandbox. Set variable to skip it.
            ELECTRON_SKIP_BINARY_DOWNLOAD = "1";

            # Set environment variables for electron-builder / npm to fetch correct ABI for better-sqlite3
            env.npm_config_build_from_source = "true";

            # Note: We use vite:build because the electron builder is handled via Nix directly.
            npmBuildScript = "vite:build";

            buildInputs = [ pkgs.electron ];
            nativeBuildInputs = [ pkgs.makeWrapper ];

            # Rebuild native modules for the electron ABI. `electron` binary uses its own ABI.
            npmRebuildFlags = [ "--target=${pkgs.electron.version}" ];

            # Only keep the necessary files defined in `build.files` inside `package.json`
            installPhase = ''
              runHook preInstall

              mkdir -p $out/lib/node_modules/video-swarm

              # Copy production assets
              cp index.html main.js preload.js package.json $out/lib/node_modules/video-swarm/
              cp -r main dist-react assets $out/lib/node_modules/video-swarm/

              # Copy src/config/supportContent.json correctly
              mkdir -p $out/lib/node_modules/video-swarm/src/config
              cp src/config/supportContent.json $out/lib/node_modules/video-swarm/src/config/

              # Copy node_modules, but we only want production dependencies
              # (npm prune in the sandbox behaves inconsistently without network, so we just copy it)
              cp -r node_modules $out/lib/node_modules/video-swarm/

              # Create electron wrapper
              mkdir -p $out/bin
              makeWrapper ${pkgs.electron}/bin/electron $out/bin/video-swarm \
                --add-flags $out/lib/node_modules/video-swarm/main.js \
                --set NODE_ENV production

              runHook postInstall
            '';

            meta = {
              description = "Desktop application for viewing hundreds of videos simultaneously with advanced masonry layouts and real-time file system monitoring";
              homepage = "https://github.com/Cerzi/videoswarm";
              license = pkgs.lib.licenses.gpl3Plus;
            };
          };
        }
      );

      apps = forAllSystems (system: {
        default = {
          type = "app";
          program = "${self.packages.${system}.default}/bin/video-swarm";
        };
      });
    };
}
