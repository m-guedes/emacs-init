;;; init-neotree.el --- Configure neotree  -*- lexical-binding: t; -*-

;; Copyright (C) 2024-2026 Miguel Guedes

;; Author: Miguel Guedes <miguel.a.guedes@gmail.com>
;; Keywords: tools
;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Code:

(defgroup init/neotree '((my/preview-scroll-size custom-variable))
  "NeoTree navigation and previews."
  :tag "Init NeoTree"
  :group 'init/navigation)

(defcustom my/neotree-expansion-exclusions '("bin" "obj" "node_modules" ".git")
  "Directory names to leave folded during recursive NeoTree expansion.
Names match exactly at any depth below the selected directory.
Selecting an excluded directory explicitly still expands it."
  :type '(repeat string)
  :group 'init/neotree
  :group 'neotree)

(use-package neotree
  :commands (neotree-find neotree-dir)
  :bind (:map neotree-mode-map
              ("^" . neotree-select-up-node)
              ("M-n" . neotree-select-next-sibling-node)
              ("M-p" . neotree-select-previous-sibling-node)
              ("SPC" . my/neotree-preview)
              ("S-SPC" . my/neotree-preview-backward)
              ("DEL" . my/neotree-preview-backward))
  :custom
  (neo-window-width 50)
  ;; Follow the current file only on explicit request.
  (neo-smart-open nil)
  (neo-autorefresh nil)
  (neo-theme 'icons)
  :config
  (keymap-set neotree-mode-map "O"
              (neotree-make-executor :dir-fn #'my/neotree-toggle-recursive)))

(provide 'init-neotree)

;;; init-neotree.el ends here
