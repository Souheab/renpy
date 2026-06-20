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
    in
    {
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
