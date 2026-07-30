;;; highlighting-test.el --- Font-lock tests for hcl-ts-mode  -*- lexical-binding: t -*-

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

;; One test per font-lock feature, plus negative tests pinning down what the
;; mode deliberately leaves unfaced.  Those negatives are the guard on the
;; minimal-syntactic rule: highlight what the grammar states, never what a
;; traversal's shape might mean in some HCL dialect.

;;; Code:

(require 'ert)
(require 'helper-test)
(require 'hcl-ts-mode)

;;; Comments

(ert-deftest font-lock--hash-comment ()
  "A `#' comment is a comment."
  (with-hcl-temp-buffer
    "# note\nx = 1\n"
    (forward-cursor-on "note")
    (should (face-at-cursor-p 'font-lock-comment-face))))

(ert-deftest font-lock--slash-comment ()
  "A `//' comment is a comment."
  (with-hcl-temp-buffer
    "// note\nx = 1\n"
    (forward-cursor-on "note")
    (should (face-at-cursor-p 'font-lock-comment-face))))

(ert-deftest font-lock--block-comment ()
  "A `/* */' comment is a comment."
  (with-hcl-temp-buffer
    "/* note */\nx = 1\n"
    (forward-cursor-on "note")
    (should (face-at-cursor-p 'font-lock-comment-face))))

;;; Literals

(ert-deftest font-lock--quoted-string ()
  "The body of a quoted template is a string."
  (with-hcl-temp-buffer
    "x = \"hello\"\n"
    (forward-cursor-on "hello")
    (should (face-at-cursor-p 'font-lock-string-face))))

(ert-deftest font-lock--heredoc-body ()
  "The body of a heredoc is a string."
  (with-hcl-temp-buffer
    "x = <<-EOT\n  hello\nEOT\n"
    (forward-cursor-on "hello")
    (should (face-at-cursor-p 'font-lock-string-face))))

(ert-deftest font-lock--number ()
  "A numeric literal is a number."
  (with-hcl-temp-buffer
    "x = 42\n"
    (forward-cursor-on "42")
    (should (face-at-cursor-p 'font-lock-number-face))))

(ert-deftest font-lock--booleans ()
  "Boolean literals are constants."
  (dolist (literal '("true" "false"))
    (with-hcl-temp-buffer
      (concat "x = " literal "\n")
      (forward-cursor-on literal)
      (should (face-at-cursor-p 'font-lock-constant-face)))))

(ert-deftest font-lock--null ()
  "A null literal is a constant."
  (with-hcl-temp-buffer
    "x = null\n"
    (forward-cursor-on "null")
    (should (face-at-cursor-p 'font-lock-constant-face))))

;;; Structure

(ert-deftest font-lock--block-identifier ()
  "A block's leading identifier is a keyword."
  (with-hcl-temp-buffer
    "job \"web\" {\n  x = 1\n}\n"
    (forward-cursor-on "job")
    (should (face-at-cursor-p 'font-lock-keyword-face))))

(ert-deftest font-lock--block-labels ()
  "The first block label is a type, later ones are names."
  (with-hcl-temp-buffer
    "resource \"aws_instance\" \"web\" {\n  x = 1\n}\n"
    (forward-cursor-on "aws_instance")
    (should (face-at-cursor-p 'font-lock-type-face))
    (forward-cursor-on "web")
    (should (face-at-cursor-p 'font-lock-function-name-face))))

(ert-deftest font-lock--attribute-name ()
  "An attribute's name is a variable name."
  (with-hcl-temp-buffer
    "region = \"eu-west-1\"\n"
    (forward-cursor-on "region")
    (should (face-at-cursor-p 'font-lock-variable-name-face))))

(ert-deftest font-lock--function-call ()
  "A called function's name is a function call."
  (with-hcl-temp-buffer
    "x = upper(\"a\")\n"
    (forward-cursor-on "upper")
    (should (face-at-cursor-p 'font-lock-function-call-face))))

(ert-deftest font-lock--object-key ()
  "An object element's key is a property name."
  (with-hcl-temp-buffer
    "x = {\n  owner = \"team\"\n}\n"
    (forward-cursor-on "owner")
    (should (face-at-cursor-p 'font-lock-property-name-face))))

;;; Negative tests -- the minimal-syntactic guarantee

(ert-deftest font-lock--traversal-root-is-unfaced ()
  "The root of a traversal carries no face.
In Terraform `aws_instance.web' names a resource; in plain HCL it means
nothing, so the mode must not guess."
  (with-hcl-temp-buffer
    "x = aws_instance.web.id\n"
    (forward-cursor-on "aws_instance")
    (should (face-at-cursor-p nil))))

(ert-deftest font-lock--traversal-attributes-are-unfaced ()
  "Attribute accesses in a traversal carry no face."
  (with-hcl-temp-buffer
    "x = aws_instance.web.id\n"
    (forward-cursor-on "\\_<id\\_>")
    (should (face-at-cursor-p nil))))

(ert-deftest font-lock--variable-reference-is-unfaced ()
  "A bare variable reference carries no face."
  (with-hcl-temp-buffer
    "x = var\n"
    (forward-cursor-on "\\_<var\\_>")
    (should (face-at-cursor-p nil))))

(provide 'highlighting-test)
;;; highlighting-test.el ends here
