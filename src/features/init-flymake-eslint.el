;;; init-flymake-eslint.el --- Configure flymake-eslint  -*- lexical-binding: t; -*-

;; Copyright (C) 2026 Miguel Guedes

;; Author: Miguel Guedes <miguel.a.guedes@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Code:

(defvar flymake-eslint-executable-name)

(defun init/flymake-eslint/enable ()
  "Lint the current JavaScript or TypeScript buffer with ESLint.

ESLint needs no language server, so this runs from the major mode
hooks rather than waiting for Eglot; `flymake-eslint-enable' turns
Flymake on.  Buffers without an ESLint installation are left alone.

Eglot replaces `flymake-diagnostic-functions' when it starts managing a
buffer, dropping the ESLint backend, so this also runs from
`eglot-managed-mode-hook' to add it back.  That hook runs in every
Eglot-managed buffer, so check the mode first."
  (when (init/is-web-programming-mode-p)
    (require 'flymake-eslint)
    (when (executable-find flymake-eslint-executable-name t)
      (flymake-eslint-enable))))

(use-package flymake-eslint
  :hook (eglot-managed-mode . init/flymake-eslint/enable)
  :init
  ;; Depth 90 runs after the mode setup, which puts the project's
  ;; node_modules/.bin on `exec-path'.
  (dolist (mode (cons 'web-mode init/web-programming-modes))
    (add-hook (intern (format "%s-hook" mode)) #'init/flymake-eslint/enable 90)))

(provide 'init-flymake-eslint)

;;; init-flymake-eslint.el ends here
