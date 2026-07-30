;;; imenu-test.el --- Imenu tests for hcl-ts-mode  -*- lexical-binding: t -*-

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

;; Plain HCL has no fixed block vocabulary, so the index is built from every
;; block rather than from named categories, and nesting in the source has to
;; survive into the menu.

;;; Code:

(require 'ert)
(require 'helper-test)
(require 'hcl-ts-mode)

(defun imenu-labels (index)
  "Collect every label in imenu INDEX, descending into submenus."
  (mapcan (lambda (entry)
            (if (and (consp (cdr entry)) (listp (cdr entry)) (consp (cadr entry)))
                (cons (car entry) (imenu-labels (cdr entry)))
              (list (car entry))))
          index))

(ert-deftest imenu--labels-a-block-with-two-labels ()
  "A block with two labels is named keyword.label1.label2."
  (with-hcl-temp-buffer
    "resource \"aws_instance\" \"web\" {\n  x = 1\n}\n"
    (should (member "resource.aws_instance.web"
                    (imenu-labels (funcall imenu-create-index-function))))))

(ert-deftest imenu--labels-a-block-with-one-label ()
  "A block with one label is named keyword.label."
  (with-hcl-temp-buffer
    "job \"web\" {\n  x = 1\n}\n"
    (should (member "job.web"
                    (imenu-labels (funcall imenu-create-index-function))))))

(ert-deftest imenu--labels-a-block-with-no-labels ()
  "A block with no labels is named after its keyword alone."
  (with-hcl-temp-buffer
    "config {\n  x = 1\n}\n"
    (should (member "config"
                    (imenu-labels (funcall imenu-create-index-function))))))

(ert-deftest imenu--indexes-nested-blocks ()
  "Nested blocks appear in the index, not just top-level ones."
  (with-hcl-temp-buffer
    "job \"web\" {\n  group \"app\" {\n    task \"server\" {\n      x = 1\n    }\n  }\n}\n"
    (let ((labels (imenu-labels (funcall imenu-create-index-function))))
      (should (member "job.web" labels))
      (should (member "group.app" labels))
      (should (member "task.server" labels)))))

(provide 'imenu-test)
;;; imenu-test.el ends here
