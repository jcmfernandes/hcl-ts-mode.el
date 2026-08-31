;;; hcl-ts-mode.el --- HCL major mode using tree-sitter  -*- lexical-binding: t -*-

;; Copyright (C) 2026 João Moreira Fernandes

;; Author:     João Moreira Fernandes <joao.fernandes@ist.utl.pt>
;; Maintainer: João Moreira Fernandes <joao.fernandes@ist.utl.pt>
;; Version:    0.1.0
;; Keywords:   languages, tools
;; Homepage:   https://github.com/jcmfernandes/hcl-ts-mode.el
;; Package-Requires: ((emacs "30.1"))

;; This program is free software; you can redistribute it and/or
;; modify it under the terms of the GNU General Public License as
;; published by the Free Software Foundation, either version 3 of
;; the License, or (at your option) any later version.

;; This program is distributed in the hope that it will be useful,
;; but WITHOUT ANY WARRANTY; without even the implied warranty of
;; MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
;; GNU General Public License for more details.
;;
;; You should have received a copy of the GNU General Public License
;; along with this program.  If not, see http://www.gnu.org/licenses.

;;; Commentary:

;; A major mode for generic HCL (HashiCorp Configuration Language) files,
;; built on the tree-sitter `hcl' grammar: font-lock, indentation, imenu and
;; defun navigation.  It covers the files that are HCL but not Terraform --
;; Packer, Nomad, Vault, Consul, Waypoint, `.tflint.hcl',
;; `.terraform.lock.hcl' -- all of which end in `.hcl' and otherwise open in
;; `fundamental-mode'.
;;
;; It is deliberately not a Terraform mode: it claims `.hcl' only and leaves
;; `.tf' and `.tfvars' to a Terraform-specific mode, so the two never compete
;; for a buffer.
;;
;; Font-lock is minimal and syntactic: it highlights what the grammar states
;; outright and never infers meaning from the shape of a traversal.  In
;; Terraform `aws_instance.web' names a resource, but in plain HCL that shape
;; means whatever the consuming tool decides, so those identifiers are left
;; unfaced rather than guessed at.
;;
;; There is no LSP client (no general-purpose HCL language server exists) and
;; no formatting: format-on-save belongs to a dedicated layer such as
;; `apheleia', which already maps tree-sitter modes to formatters.
;;
;; The grammar's parser declares ABI 15, so this needs an Emacs whose
;; `treesit-library-abi-version' is at least 15.

;;; Code:

(require 'treesit)

(declare-function treesit-parser-create "treesit.c")
(declare-function treesit-node-child "treesit.c")
(declare-function treesit-node-parent "treesit.c")
(declare-function treesit-node-start "treesit.c")
(declare-function treesit-node-type "treesit.c")

(defgroup hcl-ts nil
  "Major mode for HashiCorp Configuration Language files."
  :link '(url-link "https://github.com/hashicorp/hcl")
  :group 'languages)

(defcustom hcl-ts-indent-level 2
  "Number of columns to indent one nesting level in `hcl-ts-mode'."
  :type 'integer
  :safe #'integerp
  :group 'hcl-ts)

;;;; Syntax table

(defvar hcl-ts--syntax-table
  (let ((table (make-syntax-table)))
    ;; `_' is part of a word: identifiers such as `aws_instance' should move
    ;; and select as one unit.  `-' is symbol syntax instead, since it is also
    ;; the subtraction operator.
    (modify-syntax-entry ?_ "w" table)
    (modify-syntax-entry ?- "_" table)

    (modify-syntax-entry ?= "." table)

    (modify-syntax-entry ?\( "()" table)
    (modify-syntax-entry ?\) ")(" table)
    (modify-syntax-entry ?\[ "(]" table)
    (modify-syntax-entry ?\] ")[" table)
    (modify-syntax-entry ?{ "(}" table)
    (modify-syntax-entry ?} "){" table)

    ;; HCL has three comment forms: `#' and `//' to end of line, and `/* */'.
    (modify-syntax-entry ?# "<" table)
    (modify-syntax-entry ?\n ">" table)
    (modify-syntax-entry ?/ ". 124" table)
    (modify-syntax-entry ?* ". 23b" table)

    (modify-syntax-entry ?\" "\"" table)
    (modify-syntax-entry ?\\ "\\" table)
    table)
  "Syntax table for `hcl-ts-mode'.")

;;;; Font-lock

;; Rule order matters: within `treesit-font-lock-rules' later settings are
;; applied after earlier ones, and a rule only repaints already-faced text
;; when it says `:override t'.  `labels' therefore comes after `strings' and
;; overrides it -- a block's labels are string literals, but they name the
;; block rather than carrying a value.
(defvar hcl-ts--font-lock-rules
  (treesit-font-lock-rules
   :language 'hcl
   :feature 'comments
   '((comment) @font-lock-comment-face)

   :language 'hcl
   :feature 'strings
   '((string_lit (template_literal)) @font-lock-string-face
     (heredoc_template (template_literal)) @font-lock-string-face)

   :language 'hcl
   :feature 'numbers
   '((numeric_lit) @font-lock-number-face)

   :language 'hcl
   :feature 'constants
   '([(bool_lit) (null_lit)] @font-lock-constant-face)

   :language 'hcl
   :feature 'keywords
   '((block (identifier) @font-lock-keyword-face)
     ["if" "else" "endif" "for" "in" "endfor"] @font-lock-keyword-face)

   :language 'hcl
   :feature 'attributes
   '((attribute (identifier) @font-lock-variable-name-face))

   ;; A `string_lit' that is a direct child of `block' is a label by
   ;; definition -- the grammar gives values no such position -- so this is a
   ;; structural fact rather than an inference about a dialect's vocabulary.
   :language 'hcl
   :feature 'labels
   :override t
   '((block (identifier) :anchor
            (string_lit (template_literal) @font-lock-type-face))
     (block (string_lit) :anchor
            (string_lit (template_literal) @font-lock-function-name-face)))

   :language 'hcl
   :feature 'functions
   '((function_call (identifier) @font-lock-function-call-face))

   :language 'hcl
   :feature 'objects
   '((object_elem key: (expression (variable_expr
                                    (identifier) @font-lock-property-name-face))))

   :language 'hcl
   :feature 'brackets
   '(["(" ")" "[" "]" "{" "}"] @font-lock-bracket-face)

   :language 'hcl
   :feature 'delimiters
   '(["." ".*" "," "[*]" "=>" ":"] @font-lock-delimiter-face)

   :language 'hcl
   :feature 'operators
   '(["!"] @font-lock-negation-char-face
     ["*" "/" "%" "+" "-" ">" ">=" "<" "<=" "==" "!=" "&&" "||" "=" "?"]
     @font-lock-operator-face))
  "Tree-sitter font-lock settings for `hcl-ts-mode'.")

;;;; Indentation

(defun hcl-ts--standalone-grand-parent (_node parent _bol)
  "Anchor at the line that opens the construct enclosing PARENT.
Walks up from PARENT's own parent to the first ancestor that starts a
line, and returns that line's indentation.

Needed because HCL's `body' and `function_arguments' nodes start at their
first child rather than at a delimiter: anchoring to them directly would
anchor to the very line being indented, so each reindent would push the
line one level further right."
  (let ((node (treesit-node-parent parent)))
    (while (and node (not (hcl-ts--starts-line-p node)))
      (setq node (treesit-node-parent node)))
    (when node
      (save-excursion
        (goto-char (treesit-node-start node))
        (back-to-indentation)
        (point)))))

(defun hcl-ts--starts-line-p (node)
  "Return non-nil when NODE is the first thing on its line."
  (save-excursion
    (goto-char (treesit-node-start node))
    (looking-back "^[ \t]*" (line-beginning-position))))

;; The offsets are the symbol `hcl-ts-indent-level', not its value:
;; `treesit-simple-indent-rules' resolves a variable offset at indent time, so
;; the option stays live (buffer-local, `.dir-locals.el') instead of being
;; frozen into the rules when this file loads.
(defvar hcl-ts--indent-rules
  `((hcl
     ;; Closing delimiters return to the line that opened them.
     ((node-is "block_end") parent-bol 0)
     ((node-is "object_end") parent-bol 0)
     ((node-is "tuple_end") parent-bol 0)
     ((node-is ")") parent-bol 0)
     ;; A top-level block sits at column 0.  Two shapes reach here because
     ;; `body' starts at its first child: the file's first block is reported
     ;; with PARENT `config_file' (the matcher climbed through `body'), any
     ;; later one with PARENT `body'.  Both must precede the generic `body'
     ;; rule below, which would otherwise indent them one level.
     ((parent-is "config_file") column-0 0)
     ((n-p-gp nil "body" "config_file") column-0 0)
     ;; Block contents: attributes, nested blocks and comments.  Same split --
     ;; a body's first child is reported with PARENT `block', its siblings
     ;; with PARENT `body' -- and the two need different anchors to land on
     ;; the same column.
     ((parent-is "block") parent-bol hcl-ts-indent-level)
     ((parent-is "body") hcl-ts--standalone-grand-parent hcl-ts-indent-level)
     ;; Collections open with a delimiter on the enclosing line, so anchoring
     ;; to the collection's own line is both correct and stable.
     ((parent-is "object") parent-bol hcl-ts-indent-level)
     ((parent-is "tuple") parent-bol hcl-ts-indent-level)
     ;; Function arguments, with the same first-child/sibling split.
     ((parent-is "function_call") parent-bol hcl-ts-indent-level)
     ((parent-is "function_arguments")
      hcl-ts--standalone-grand-parent hcl-ts-indent-level)))
  "Tree-sitter indentation rules for `hcl-ts-mode'.")

;;;; Block names, shared by imenu and defun navigation

(defun hcl-ts--block-labels (node)
  "Return the string labels of block NODE, in source order, unquoted."
  (mapcar (lambda (label)
            (if-let* ((body (car (treesit-filter-child
                                  label
                                  (lambda (n)
                                    (equal (treesit-node-type n)
                                           "template_literal"))))))
                (treesit-node-text body t)
              ""))
          (treesit-filter-child
           node
           (lambda (n) (equal (treesit-node-type n) "string_lit")))))

(defun hcl-ts--block-name (node)
  "Return a name for block NODE: its keyword and labels joined by dots.
Plain HCL has no fixed block vocabulary -- `job', `source', `policy' and
`resource' are all just identifiers -- so the name is built from what the
block says about itself rather than from a known category."
  (when (equal (treesit-node-type node) "block")
    (when-let* ((keyword (car (treesit-filter-child
                               node
                               (lambda (n)
                                 (equal (treesit-node-type n) "identifier"))))))
      (string-join (cons (treesit-node-text keyword t)
                         (hcl-ts--block-labels node))
                   "."))))

;;;; Major mode

;;;###autoload
(define-derived-mode hcl-ts-mode prog-mode "HCL"
  "Major mode for HashiCorp Configuration Language files, using tree-sitter.

\\{hcl-ts-mode-map}"
  :group 'hcl-ts
  :syntax-table hcl-ts--syntax-table

  ;; The grammar source is registered at load time (end of this file), so by
  ;; the time the mode runs, `treesit-install-language-grammar' knows where to
  ;; fetch it from.
  ;;
  ;; This probe is quiet because a missing grammar is the expected state on
  ;; first use, and it is about to be fixed: left to warn, it greets anyone
  ;; opening their first .hcl file with a wall of "cannot open shared object
  ;; file" lines, one per name treesit probed, immediately before installing
  ;; the grammar successfully.
  (unless (treesit-ready-p 'hcl t)
    (treesit-install-language-grammar 'hcl))

  ;; Settings that stand on their own, so the buffer keeps comments, electric
  ;; pairs and outlines even when the grammar could not be had.
  (setq-local comment-start "#"
              comment-end ""
              comment-use-syntax t
              comment-start-skip "\\(?:#+\\|//+\\|/\\*+\\)\\s *"
              electric-indent-chars (append "{}[]()" electric-indent-chars)
              ;; Unlike Terraform's, this cannot enumerate block keywords --
              ;; any identifier can open a block -- so it matches the shape of
              ;; a block header instead.
              outline-regexp "[ \t]*[[:alpha:]_][[:alnum:]_-]*\\(?:[ \t]+\"[^\"]*\"\\)*[ \t]*{")

  ;; Everything below needs a parser.  `treesit-install-language-grammar'
  ;; reports a failed install as a warning and returns normally, so without
  ;; this guard the next form would signal `treesit-load-language-error' at
  ;; anyone who is offline or lacks a C compiler -- where Emacs's own ts modes
  ;; fall back to their non-tree-sitter parent.  This second probe is loud: by
  ;; now a missing grammar is a genuine failure, and worth reporting.
  (when (treesit-ready-p 'hcl)
    (treesit-parser-create 'hcl)

    (setq-local treesit-simple-indent-rules hcl-ts--indent-rules)

    ;; Navigation treats every block as a defun, nested ones included:
    ;; `treesit-defun-prefer-top-level' is left nil because a nested block is a
    ;; real unit in HCL (a Nomad `task', a Packer `provisioner'), so
    ;; `beginning-of-defun' should stop at the innermost one.
    (setq-local treesit-defun-type-regexp "\\`block\\'"
                treesit-defun-name-function #'hcl-ts--block-name)

    ;; Imenu indexes every block for the same reason, and because
    ;; `treesit-simple-imenu-settings' builds its index from a sparse tree,
    ;; source nesting becomes menu nesting for free.
    (setq-local treesit-font-lock-settings hcl-ts--font-lock-rules
                treesit-font-lock-feature-list
                '((comments)
                  (keywords strings numbers constants attributes labels)
                  (functions objects brackets delimiters operators)
                  ())
                treesit-simple-imenu-settings
                `((nil "\\`block\\'" nil ,#'hcl-ts--block-name)))

    (treesit-major-mode-setup)))

;; Grammar source, registered once at load time.  Pinned rather than tracking
;; the default branch: the font-lock and imenu rules above are written against
;; this grammar's node names, and the parser declares ABI 15, so an unpinned
;; grammar can also move to an ABI the user's Emacs cannot load.
;;
;; The revision has to be a branch or tag rather than the commit it resolves
;; to: `treesit-install-language-grammar' passes it to `git clone --depth 1
;; -b', which rejects a bare hash.  v1.2.0 is
;; fad991865fee927dd1de5e172fb3f08ac674d914.
;;
;; Registered only when the user has not registered `hcl' themselves; an entry
;; added here would otherwise take precedence over theirs.
(unless (assq 'hcl treesit-language-source-alist)
  (add-to-list 'treesit-language-source-alist
               '(hcl "https://github.com/tree-sitter-grammars/tree-sitter-hcl"
                     "v1.2.0")))

;; `.hcl' only.  Files that are HCL without saying so -- Nomad's `.nomad', the
;; Terraform CLI's `.terraformrc' -- are one `add-to-list' away in user
;; config; see the README.
;;;###autoload
(add-to-list 'auto-mode-alist '("\\.hcl\\'" . hcl-ts-mode))

(provide 'hcl-ts-mode)
;;; hcl-ts-mode.el ends here
