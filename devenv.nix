{ pkgs, ... }:

let
  # The CI matrix sets $EMACS_PKG to one of these keys to test across versions.
  # Unset (local dev) -> current stable. -nox builds keep the closures small
  # and X-free, which is all the batch test suite needs.
  #
  # The package declares Emacs 30.1 as its floor, but no nixpkgs channel still
  # ships that exact point release, so the floor itself is not covered here;
  # emacs31 is the forward-compatibility canary instead.
  emacsByKey = {
    emacs30 = pkgs.emacs30-nox;       # 30.2    (current stable)
    emacs31 = pkgs.emacs31-nox;       # 31.0.90 (pretest)
  };
  key = let v = builtins.getEnv "EMACS_PKG"; in if v == "" then "emacs30" else v;
  emacs = emacsByKey.${key} or
    (throw "EMACS_PKG=${key} must be one of: ${toString (builtins.attrNames emacsByKey)}");

  # Eldev drives the whole gate (test, compile, lint, doctor).  nixpkgs has
  # only its Elisp (emacsPackages.eldev), not the `eldev' launcher, so take
  # both from the upstream release and point ELDEV_LOCAL at it -- that is the
  # launcher's supported way to skip bootstrapping itself from MELPA.
  eldevSrc = pkgs.fetchFromGitHub {
    owner = "emacs-eldev";
    repo = "eldev";
    rev = "1.11.2";
    hash = "sha256-X23/tnSbdqW1Xcuz4Hnrv5o1VNAm37H+1sOH+vZVGM4=";
  };
  eldev = pkgs.writeShellScriptBin "eldev" ''
    export ELDEV_LOCAL="${eldevSrc}"
    export ELDEV_EMACS="${emacs}/bin/emacs"
    exec ${eldevSrc}/bin/eldev "$@"
  '';
in
{
  # Tooling needed to develop and test hcl-ts-mode.
  packages = [
    # Emacs runs the package and the ERT suite.  The HCL grammar is ABI 15, so
    # this Emacs must link a libtree-sitter that loads it (0.25+); both builds
    # above do.
    emacs

    # `eldev test|compile|lint|doctor' -- the CI gate.
    eldev

    # The tree-sitter HCL grammar is cloned (git) and built (C compiler) on
    # first mode activation; without it every test that opens a buffer fails.
    pkgs.git
    pkgs.gcc
  ];

  enterShell = ''
    echo "hcl-ts-mode dev shell"
    echo "  emacs $(emacs --version | head -1 | cut -d' ' -f3)"
    echo "  eldev $(eldev --version 2>/dev/null | head -1 | cut -d' ' -f2)"
    echo
    echo "Run 'eldev test' for the ERT suite, or the full CI gate:"
    echo "  eldev -p -TC test && eldev -TC compile --warnings-as-errors \\"
    echo "    && eldev -p -TC lint && eldev -p -TC doctor"
  '';
}
