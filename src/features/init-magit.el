;;; init-magit.el --- Configure magit  -*- lexical-binding: t; -*-

;; Copyright (C) 2015-2026 Miguel Guedes

;; Author: Miguel Guedes <miguel.a.guedes@gmail.com>
;; Keywords: tools
;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Code:

(defgroup init/magit '((my/preview-scroll-size custom-variable))
  "Magit previews."
  :group 'init/navigation)

;; Declared special so the `let' below binds it dynamically even before magit
;; has loaded.
(defvar magit-display-buffer-function)

(defvar-local init/magit--previous-revision-oid nil
  "Commit displayed by the last refresh of this revision buffer.")

(defun init/magit/display-buffer (buffer)
  "Display BUFFER, reusing visible diff and process buffers.
Open hidden diff and process buffers in another window.  Display other
Magit buffers in the selected window."
  (display-buffer
   buffer (if (with-current-buffer buffer
                (derived-mode-p 'magit-diff-mode 'magit-process-mode))
              (if (get-buffer-window buffer)
                  '(display-buffer-reuse-window)
                '(nil (inhibit-same-window . t)))
            '(display-buffer-same-window))))

(defun init/magit/reset-revision-preview ()
  "Start at the top when a revision preview changes commits."
  (unless (equal init/magit--previous-revision-oid magit-buffer-revision-oid)
    (setq init/magit--previous-revision-oid magit-buffer-revision-oid)
    (when magit-display-buffer-noselect
      (dolist (window (get-buffer-window-list nil nil t))
        (set-window-point window (point-min))
        (set-window-start window (point-min))))))

(defun init/magit/enable ()
  "Track commit changes in the current revision buffer."
  ;; Magit reinitializes the major mode before a new revision is rendered.
  (setq-local init/magit--previous-revision-oid magit-buffer-revision-oid)
  (add-hook 'magit-refresh-buffer-hook #'init/magit/reset-revision-preview nil t))

(defun my/magit/status-other-window ()
  "Show magit status in the other window."
  (interactive)
  (let ((magit-display-buffer-function #'magit-display-buffer-traditional))
    (magit-status)))

(use-package magit
  :custom
  ;; Don't ask to save buffers
  (magit-save-repository-buffers nil)
  (magit-display-buffer-function #'init/magit/display-buffer)
  ;; Enable word-level diff highlighting in all hunks.
  (magit-diff-refine-hunk 'all)

  :hook (magit-revision-mode . init/magit/enable)
  :bind (("C-x g"   . magit-status)
         ("C-x 4 g" . my/magit/status-other-window)
         :map magit-mode-map
         ([remap magit-diff-show-or-scroll-up] . my/magit/preview-revision)
         ([remap magit-diff-show-or-scroll-down] . my/magit/preview-revision-backward)
         :map magit-diff-mode-map
         ("SPC" . my/scroll-preview)
         ("S-SPC" . my/scroll-preview-backward)
         ("DEL" . my/scroll-preview-backward)
         :map magit-diff-section-map
         ("SPC" . my/magit/preview-file)
         ("S-SPC" . my/magit/preview-file-backward)
         ("DEL" . my/magit/preview-file-backward)))

(provide 'init-magit)

;;; init-magit.el ends here
