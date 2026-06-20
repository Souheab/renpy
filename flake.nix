{
  description = "Ren'Py developer environment";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs =
    { nixpkgs, ... }:
    let
      systems = [
        "aarch64-darwin"
        "aarch64-linux"
        "x86_64-darwin"
        "x86_64-linux"
      ];

      forAllSystems =
        function:
        nixpkgs.lib.genAttrs systems (
          system:
          function (import nixpkgs {
            inherit system;
          })
        );

      renpyFor =
        pkgs:
        let
          python = pkgs.python312;

          pythonEnv = python.withPackages (
            ps: with ps; [
              chardet
              cython
              future
              jinja2
              pefile
              pkgconfig
              pysocks
              requests
              rsa
              setuptools
              six
              sphinx
              sphinx-rtd-dark-mode
              sphinx-rtd-theme
              sphinx-tabs
              websockets
            ]
          );

          buildLibraries = with pkgs; [
            assimp
            ffmpeg
            freetype
            fribidi
            harfbuzz
            libjpeg
            libpng
            openssl
            SDL2
            SDL2_gfx
            SDL2_image
            SDL2_mixer
            SDL2_ttf
            zlib
          ];

          runtimeLibraries =
            buildLibraries
            ++ pkgs.lib.optionals pkgs.stdenv.isLinux (with pkgs; [
              libGL
              libGLU
              libpulseaudio
              libxkbcommon
              libx11
              libxcursor
              libxi
              libxinerama
              libxrandr
              libxrender
              wayland
            ]);
        in
        pkgs.stdenv.mkDerivation {
          pname = "renpy";
          version = "8.99.99";

          src = pkgs.lib.cleanSource ./.;

          nativeBuildInputs = with pkgs; [
            makeWrapper
            pkg-config
            pythonEnv
          ];

          buildInputs = buildLibraries;

          buildPhase = ''
            runHook preBuild

            export RENPY_CYTHON=cython
            ${pkgs.lib.optionalString pkgs.stdenv.isLinux ''
              export LD_LIBRARY_PATH=${pkgs.lib.makeLibraryPath runtimeLibraries}
            ''}
            ${pkgs.lib.optionalString pkgs.stdenv.isDarwin ''
              export DYLD_LIBRARY_PATH=${pkgs.lib.makeLibraryPath runtimeLibraries}
            ''}
            ${pythonEnv}/bin/python setup.py build_ext \
              -b tmp/build/lib.renpy-nix \
              -t tmp/build/tmp.renpy-nix \
              --inplace \
              -j "$NIX_BUILD_CORES"
            ${pythonEnv}/bin/python distribute.py --link-directories
            ${pythonEnv}/bin/python renpy.py launcher compile

            runHook postBuild
          '';

          installPhase = ''
            runHook preInstall

            mkdir -p "$out/share/renpy" "$out/bin"
            cp -R . "$out/share/renpy"

            makeWrapper ${pythonEnv}/bin/python "$out/bin/renpy" \
              --add-flags "$out/share/renpy/renpy.py" \
              --set-default RENPY_BASE "$out/share/renpy" \
              ${pkgs.lib.optionalString pkgs.stdenv.isLinux ''
                --prefix LD_LIBRARY_PATH : ${pkgs.lib.makeLibraryPath runtimeLibraries}
              ''} \
              ${pkgs.lib.optionalString pkgs.stdenv.isDarwin ''
                --prefix DYLD_LIBRARY_PATH : ${pkgs.lib.makeLibraryPath runtimeLibraries}
              ''}

            runHook postInstall
          '';
        };
    in
    {
      packages = forAllSystems (
        pkgs:
        rec {
          renpy = renpyFor pkgs;
          default = renpy;
        }
      );

      apps = forAllSystems (
        pkgs:
        rec {
          renpy = {
            type = "app";
            program = "${renpyFor pkgs}/bin/renpy";
          };
          default = renpy;
        }
      );

      devShells = forAllSystems (
        pkgs:
        let
          python = pkgs.python312;

          nativeTools = with pkgs; [
            pkg-config
            uv
            python
          ];

          buildLibraries = with pkgs; [
            assimp
            ffmpeg
            freetype
            fribidi
            harfbuzz
            libjpeg
            libpng
            openssl
            SDL2
            SDL2_gfx
            SDL2_image
            SDL2_mixer
            SDL2_ttf
            zlib
          ];

          runtimeLibraries =
            buildLibraries
            ++ pkgs.lib.optionals pkgs.stdenv.isLinux (with pkgs; [
              libGL
              libGLU
              libpulseaudio
              libxkbcommon
              libx11
              libxcursor
              libxi
              libxinerama
              libxrandr
              libxrender
              wayland
            ]);
        in
        {
          default = pkgs.mkShell {
            packages = nativeTools ++ buildLibraries;

            LD_LIBRARY_PATH = pkgs.lib.optionalString pkgs.stdenv.isLinux (
              pkgs.lib.makeLibraryPath runtimeLibraries
            );

            DYLD_LIBRARY_PATH = pkgs.lib.optionalString pkgs.stdenv.isDarwin (
              pkgs.lib.makeLibraryPath runtimeLibraries
            );

            UV_PYTHON = "${python}/bin/python";
            UV_PYTHON_DOWNLOADS = "never";

            shellHook = ''
              echo "Ren'Py development shell"
              echo "Run 'uv sync' to create .venv, then './run.sh --build' or './run.sh'."
            '';
          };
        }
      );
    };
}
