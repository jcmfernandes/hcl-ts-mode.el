;;; indentation-test.el --- Indentation tests for hcl-ts-mode  -*- lexical-binding: t -*-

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

;; The gate on the indent anchors.  Block contents hang off a `body' node
;; whose own start is its first child, so the anchor has to reach past it to
;; the enclosing `block' -- these tests are what proves that reach is right at
;; every depth, and that top-level blocks still sit at column 0.

;;; Code:

(require 'ert)
(require 'helper-test)
(require 'hcl-ts-mode)

;;; Blocks

(ert-deftest indentation--top-level-block ()
  "A top-level block starts at column 0."
  (with-hcl-temp-buffer
    "\n  job \"web\" {\n}\n"
    (should (= (indentation-of "job") 0))))

(ert-deftest indentation--attribute-in-block ()
  "An attribute inside a block indents one level."
  (with-hcl-temp-buffer
    "job \"web\" {\nregion = \"eu\"\n}\n"
    (should (= (indentation-of "region") 2))))

(ert-deftest indentation--nested-block ()
  "A nested block indents one level past its parent."
  (with-hcl-temp-buffer
    "job \"web\" {\ngroup \"app\" {\n}\n}\n"
    (should (= (indentation-of "group") 2))))

(ert-deftest indentation--attribute-in-nested-block ()
  "An attribute two blocks deep indents two levels."
  (with-hcl-temp-buffer
    "job \"web\" {\n  group \"app\" {\ncount = 3\n}\n}\n"
    (should (= (indentation-of "count") 4))))

(ert-deftest indentation--block-closing-brace ()
  "A block's closing brace aligns with the line that opened it."
  (with-hcl-temp-buffer
    "job \"web\" {\n  group \"app\" {\n      }\n}\n"
    (should (= (indentation-of "      }") 2))))

(ert-deftest indentation--top-level-closing-brace ()
  "A top-level block's closing brace returns to column 0."
  (with-hcl-temp-buffer
    "job \"web\" {\n  region = \"eu\"\n    }\n"
    (should (= (indentation-of "    }") 0))))

;;; Collections

(ert-deftest indentation--object-element ()
  "An object element indents one level past the object."
  (with-hcl-temp-buffer
    "meta = {\nowner = \"team\"\n}\n"
    (should (= (indentation-of "owner") 2))))

(ert-deftest indentation--object-closing-brace ()
  "An object's closing brace aligns with the line that opened it."
  (with-hcl-temp-buffer
    "meta = {\n  owner = \"team\"\n     }\n"
    (should (= (indentation-of "     }") 0))))

(ert-deftest indentation--tuple-element ()
  "A tuple element indents one level past the tuple."
  (with-hcl-temp-buffer
    "dcs = [\n\"dc1\",\n]\n"
    (should (= (indentation-of "dc1") 2))))

(ert-deftest indentation--tuple-closing-bracket ()
  "A tuple's closing bracket aligns with the line that opened it."
  (with-hcl-temp-buffer
    "dcs = [\n  \"dc1\",\n    ]\n"
    (should (= (indentation-of "    \\]") 0))))

(ert-deftest indentation--function-argument ()
  "A function argument on its own line indents one level."
  (with-hcl-temp-buffer
    "x = merge(\n{},\n)\n"
    (should (= (indentation-of "{}") 2))))

;;; Comments and blank lines

(ert-deftest indentation--comment-in-block ()
  "A comment inside a block indents like the code around it."
  (with-hcl-temp-buffer
    "job \"web\" {\n# note\n}\n"
    (should (= (indentation-of "# note") 2))))

;;; The option stays live

(ert-deftest indentation--respects-indent-level ()
  "`hcl-ts-indent-level' set buffer-locally takes effect.
The rules hold the symbol rather than its value, so a `.dir-locals.el'
setting applies without reloading the mode."
  (with-hcl-temp-buffer
    "job \"web\" {\nregion = \"eu\"\n}\n"
    (setq-local hcl-ts-indent-level 4)
    (should (= (indentation-of "region") 4))))

;;; Whole-buffer stability

(ert-deftest indentation--is-idempotent ()
  "Reindenting already-correct source changes nothing."
  (let ((source "job \"web\" {\n  datacenters = [\n    \"dc1\",\n  ]\n\n  group \"app\" {\n    count = 3\n\n    task \"server\" {\n      config {\n        image = \"nginx\"\n      }\n    }\n  }\n}\n"))
    (with-hcl-temp-buffer
      source
      (indent-region (point-min) (point-max))
      (should (equal (buffer-string) source)))))

(provide 'indentation-test)
;;; indentation-test.el ends here
