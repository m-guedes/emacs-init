;;; init-diff-hl.el --- Configure diff-hl  -*- lexical-binding: t; -*-

;; Copyright (C) 2026 Miguel Guedes

;; Author: Miguel Guedes <miguel.a.guedes@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Code:

(defun my/diff-hl-refresh ()
  "Refresh VC state and change indicators for the current buffer."
  (interactive)
  (with-current-buffer (or (buffer-base-buffer) (current-buffer))
    (vc-refresh-state))
  (diff-hl-update))

(defun my/diff-hl-stage-hunk ()
  "Confirm and stage the hunk at point."
  (interactive)
  (unless (diff-hl-hunk-overlay-at (point))
    (user-error "No hunk at point"))
  (when (yes-or-no-p "Stage current hunk? ")
    (diff-hl-stage-current-hunk)))

(use-package diff-hl
  :demand t
  :bind (:map diff-hl-mode-map
              ("C-x C-g !" . my/diff-hl-refresh)
              ("C-x C-g =" . diff-hl-show-hunk)
              ("C-x C-g p" . diff-hl-previous-hunk)
              ("C-x C-g n" . diff-hl-next-hunk)
              ("C-x C-g s" . my/diff-hl-stage-hunk)
              ("C-x C-g r" . diff-hl-revert-hunk)
              ("C-x C-g SPC" . diff-hl-mark-hunk))
  :hook (magit-post-refresh . diff-hl-magit-post-refresh)
  :custom
  (diff-hl-autohide-margin t)
  (diff-hl-flydiff-delay 2)
  (diff-hl-highlight-reference-function nil)
  (diff-hl-show-staged-changes t)
  (diff-hl-update-async t)
  :config
  (diff-hl-flydiff-mode 1)
  (global-diff-hl-mode 1))

(provide 'init-diff-hl)

;;; init-diff-hl.el ends here
