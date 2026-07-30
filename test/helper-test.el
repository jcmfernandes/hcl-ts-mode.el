;;; helper-test.el --- Helpers for the hcl-ts-mode suite  -*- lexical-binding: t -*-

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

;; Shared fixtures for the ERT suite: a temp-buffer macro that activates the
;; mode and fontifies, cursor positioning by regexp, and face assertions.

;;; Code:

(require 'hcl-ts-mode)

(defmacro with-hcl-temp-buffer (code &rest body)
  "Insert CODE in a temp buffer, enable `hcl-ts-mode', then run BODY.
The buffer is fully fontified and point starts at `point-min'."
  (declare (indent 0) (debug t))
  `(with-temp-buffer
     (insert ,code)
     (goto-char (point-min))
     (hcl-ts-mode)
     (font-lock-ensure)
     ,@body))

(defun forward-cursor-on (pattern)
  "Move point to the start of the next match of PATTERN."
  (let ((case-fold-search nil))
    (re-search-forward pattern))
  (goto-char (match-beginning 0)))

(defun face-at-cursor-p (face)
  "Return non-nil when the face at point is FACE."
  (eq (face-at-point) face))

(defun indentation-of (pattern)
  "Reindent the line holding the next match of PATTERN and return its column."
  (forward-cursor-on pattern)
  (call-interactively 'indent-for-tab-command)
  (current-indentation))

(provide 'helper-test)
;;; helper-test.el ends here
