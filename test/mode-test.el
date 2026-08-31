;;; mode-test.el --- Mode setup tests for hcl-ts-mode  -*- lexical-binding: t -*-

;; Copyright (C) 2026 João Moreira Fernandes

;; Author: João Moreira Fernandes <anusko@gmail.com>

;; This program is free software; you can redistribute it and/or modify
;; it under the terms of the GNU General Public License as published by
;; the Free Software Foundation, either version 3 of the License, or
;; (at your option) any later version.

;; This program is distributed in the hope that it will be useful,
;; but WITHOUT ANY WARRANTY; without even the implied warranty of
;; MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
;; GNU General Public License for more details.

;; You should have received a copy of the GNU General Public License
;; along with this program.  If not, see <http://www.gnu.org/licenses/>.

;;; Commentary:

;; File association, grammar registration, comment syntax and defun
;; navigation -- the wiring that has to hold before any of the other suites
;; mean anything.

;;; Code:

(require 'ert)
(require 'helper-test)
(require 'hcl-ts-mode)
(require 'cl-lib)

(ert-deftest mode--claims-hcl-files ()
  "`.hcl' files open in `hcl-ts-mode'."
  (should (eq (cdr (assoc "\\.hcl\\'" auto-mode-alist)) 'hcl-ts-mode)))

(ert-deftest mode--leaves-terraform-files-alone ()
  "The mode claims no Terraform extension.
`.tf' and `.tfvars' belong to a Terraform-specific mode; overlapping would
make which mode wins depend on load order."
  (with-temp-buffer
    (dolist (name '("main.tf" "vars.tfvars"))
      (should-not (eq (assoc-default name auto-mode-alist #'string-match-p)
                      'hcl-ts-mode)))))

(ert-deftest mode--registers-the-grammar-source ()
  "The grammar source is registered, pinned to an ABI 15 tag."
  (let ((entry (assq 'hcl treesit-language-source-alist)))
    (should entry)
    (should (equal (nth 1 entry)
                   "https://github.com/tree-sitter-grammars/tree-sitter-hcl"))
    (should (equal (nth 2 entry) "v1.2.0"))))

(ert-deftest mode--defers-to-a-user-registered-grammar-source ()
  "Loading the mode leaves a user's own `hcl' recipe alone.
`add-to-list' pushes to the front and grammar lookup takes the first match,
so registering unconditionally would silently override user config."
  (let ((treesit-language-source-alist
         '((hcl "https://example.invalid/fork" "my-revision"))))
    (load "hcl-ts-mode" nil t)
    (should (equal (assq 'hcl treesit-language-source-alist)
                   '(hcl "https://example.invalid/fork" "my-revision")))))

(ert-deftest mode--derives-from-prog-mode ()
  "The mode is a `prog-mode', so `prog-mode-hook' setups apply."
  (with-hcl-temp-buffer
    "x = 1\n"
    (should (derived-mode-p 'prog-mode))))

(ert-deftest mode--comment-syntax ()
  "Commenting a region uses HCL's `#' form."
  (with-hcl-temp-buffer
    "x = 1\n"
    (should (equal comment-start "#"))
    (comment-region (point-min) (point-max))
    (should (string-prefix-p "#" (buffer-string)))))

(ert-deftest mode--comment-syntax-recognises-block-comments ()
  "Point inside a `/* */' comment is recognised as being in a comment."
  (with-hcl-temp-buffer
    "/*\n x = 1\n*/\n"
    (forward-cursor-on "x")
    (should (nth 4 (syntax-ppss)))))

(ert-deftest mode--defun-navigation-finds-enclosing-block ()
  "`beginning-of-defun' lands on the enclosing block, not the outermost one.
Nested blocks are real units in HCL, so navigation must stop at the
innermost one containing point."
  (with-hcl-temp-buffer
    "job \"web\" {\n  group \"app\" {\n    count = 3\n  }\n}\n"
    (forward-cursor-on "count")
    (beginning-of-defun)
    ;; `beginning-of-defun' leaves point at the start of the defun's line,
    ;; not at the defun's first character.
    (should (looking-at-p "[ \t]*group"))))

(ert-deftest mode--which-function-reports-the-block ()
  "`treesit-defun-name' names the block point is in."
  (with-hcl-temp-buffer
    "job \"web\" {\n  count = 3\n}\n"
    (forward-cursor-on "count")
    (should (equal (treesit-defun-name (treesit-defun-at-point)) "job.web"))))

(ert-deftest mode--survives-an-unavailable-grammar ()
  "A grammar that cannot be had leaves a usable buffer rather than an error.
`treesit-install-language-grammar' reports a failed install as a warning and
returns normally, so without a check the mode would reach
`treesit-parser-create' and signal `treesit-load-language-error' at anyone
offline or without a C compiler."
  (cl-letf (((symbol-function 'treesit-ready-p) (lambda (&rest _) nil))
            ((symbol-function 'treesit-install-language-grammar) #'ignore))
    (with-temp-buffer
      (insert "job \"web\" {\n  count = 3\n}\n")
      (hcl-ts-mode)                     ; must not signal
      (should (derived-mode-p 'prog-mode))
      ;; The settings that do not need a parser still apply ...
      (should (equal comment-start "#"))
      ;; ... and the ones that do were skipped.
      (should-not (treesit-parser-list)))))

(provide 'mode-test)
;;; mode-test.el ends here
