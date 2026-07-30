# hcl-ts-mode

An Emacs major mode for generic [HCL](https://github.com/hashicorp/hcl) files,
built on the tree-sitter `hcl` grammar.

It covers the files that are HCL but not Terraform — Packer, Nomad, Vault,
Consul, Waypoint, `.tflint.hcl`, `.terraform.lock.hcl` — all of which end in
`.hcl` and otherwise open in `fundamental-mode`.

## What it does

- **Font-lock** — comments, strings (quoted and heredoc), numbers, booleans and
  null, block keywords and labels, attribute names, function calls, object
  keys, operators and delimiters.
- **Indentation** — blocks, nested blocks, objects, tuples and multi-line
  function arguments, with a configurable width.
- **Imenu** — every block in the file, nested the way the source nests.
- **Navigation** — each block is a defun, so `beginning-of-defun`,
  `end-of-defun` and `which-function-mode` work on blocks.
- **Outline** — `outline-minor-mode` folds blocks with no extra setup.

## What it deliberately does not do

**Highlight by guessing.** Font-lock is minimal and syntactic: it faces what
the grammar states outright and never infers meaning from the shape of a
traversal. In Terraform `aws_instance.web` names a resource, but in plain HCL
that shape means whatever the consuming tool decides, so those identifiers are
left unfaced rather than guessed at.

**Terraform.** [`terraform-ts-mode`](https://github.com/jcmfernandes/terraform-ts-mode)
owns `.tf` and `.tfvars` and drives `terraform-ls`. This mode claims `.hcl`
only, so the two never compete for a buffer.

**Language server.** There is no general-purpose HCL language server —
`terraform-ls` understands Terraform, not HCL-at-large — so there is nothing to
integrate with.

**Formatting.** Format-on-save belongs to a dedicated layer such as
[apheleia](https://github.com/radian-software/apheleia), which already maps
tree-sitter modes to formatters. A mode that installs its own save hook can
silently double-format against whatever you already run.

## Requirements

- Emacs 30.1 or newer.
- An Emacs whose `treesit-library-abi-version` is at least **15**
  (libtree-sitter 0.25+). The HCL grammar's parser declares ABI 15 and will not
  load on an older library. Check with `M-: (treesit-library-abi-version)`.
- `git` and a C compiler, to build the grammar on first use.

The grammar itself is installed automatically the first time you open a `.hcl`
file. The source is pinned to `v1.2.0` rather than tracking the default branch,
since an unpinned grammar can move to an ABI your Emacs cannot load.

## Installation

With `use-package` and straight.el:

```elisp
(use-package hcl-ts-mode
  :straight (:host github :repo "jcmfernandes/hcl-ts-mode"))
```

## Configuration

```elisp
(setq hcl-ts-indent-level 2)   ; default
```

`hcl-ts-indent-level` is read at indent time, so setting it in
`.dir-locals.el` or buffer-locally takes effect immediately — no need to
reload the mode.

### Other HCL files

The mode claims `\.hcl\'`. HCL files that don't say so are one line away:

```elisp
;; Nomad job specs and the Terraform CLI config are HCL too.
(add-to-list 'auto-mode-alist '("\\.nomad\\'" . hcl-ts-mode))
(add-to-list 'auto-mode-alist '("\\.terraformrc\\'" . hcl-ts-mode))
```

### Formatting

Wire `hclfmt` up through apheleia, in your own config:

```elisp
(with-eval-after-load 'apheleia
  (add-to-list 'apheleia-formatters '(hclfmt . ("hclfmt")))
  (add-to-list 'apheleia-mode-alist '(hcl-ts-mode . hclfmt)))
```

## Development

The repo ships a devenv shell with Emacs, Eldev and the toolchain the grammar
needs:

```sh
direnv allow          # or: devenv shell
eldev test            # the ERT suite
```

The full CI gate, which is what GitHub Actions runs against Emacs 30 and 31:

```sh
eldev -p -TC test && eldev -TC compile --warnings-as-errors \
  && eldev -p -TC lint && eldev -p -TC doctor
```

## License

GPL-3.0-or-later. See [LICENSE](LICENSE).
