{
  description = "Cargo.toml extras for toml-ts-mode";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-parts.url = "github:hercules-ci/flake-parts";
    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      # One nixpkgs closure, so the formatter shares the package set.
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # The house Emacs package build, ERT run, lint gate and formatter.
    common.url = "github:nagy/common";
  };

  outputs =
    inputs@{
      flake-parts,
      treefmt-nix,
      common,
      ...
    }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [
        treefmt-nix.flakeModule
        common.flakeModules.treefmt
        common.flakeModules.emacs
      ];

      # The toml grammar the suite needs is an ELF library, so every output
      # stays tied to one platform.
      systems = [ "x86_64-linux" ];

      perSystem =
        { pkgs, ... }:
        let
          # The package needs Emacs 31: `toml-ts-mode' and `treesit' are
          # builtins of it, and the lint gate has to know the same builtin
          # package list.  The part draws every dependency from the package set
          # of the Emacs it builds with, so this one set serves both.
          emacsPackages = pkgs.emacsPackagesFor pkgs.emacs31;
        in
        {
          # Version, description, licence, homepage and maintainers come from
          # the header of toml-ts-cargo-mode.el.  The ERT suite runs inside the
          # package build, and the package is also `checks.toml-ts-cargo-mode',
          # which is what `nix flake check' gates.
          nagy.emacs = {
            enable = true;
            src = ./.;
            name = "toml-ts-cargo-mode";
            emacs = pkgs.emacs31;

            # The grammar is for the suite alone: it drives real
            # `toml-ts-mode' buffers, so without it every treesit-dependent
            # test skips itself.  The aggregated form is the only one a wrapped
            # Emacs can see, because an individual `tree-sitter-*' derivation
            # keeps its library in `parser/' and only the wrapper fills
            # `treesit-extra-load-path'.
            buildRequires = [
              (emacsPackages.treesit-grammars.with-grammars (grammars: [
                grammars.tree-sitter-toml
              ]))
            ];

            # The symbols use the shorter `toml-ts-cargo-' prefix, which
            # package-lint cannot derive from the file name.
            lint.prefixes = [ "toml-ts-cargo" ];

            # The suite runs ad hoc in the shell, so the CLI that compiles and
            # inspects grammars belongs there; the grammar itself arrives
            # through `buildRequires'.
            devShell.extraPackages = [ pkgs.tree-sitter ];
          };
        };
    };
}
