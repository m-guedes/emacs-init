;;; my-magit.el --- Magit previews  -*- lexical-binding: t; -*-

;; Copyright (C) 2026 Miguel Guedes

;; Author: Miguel Guedes <miguel.a.guedes@gmail.com>
;; Keywords: tools, vc
;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Code:

(defvar magit-display-buffer-function)

(declare-function magit-section-match "magit-section" (condition &optional section))
(declare-function magit-diff-show-or-scroll "magit-diff" (fn))
(declare-function magit-diff-visit-file "magit-diff" (&optional other-window))
(declare-function my/scroll-half-window "my-window" (&optional backward))

(defvar-local my/magit--preview nil
  "Source position, modification tick, window and buffer of the last preview.")

(defun my/magit--preview-window ()
  "Return the live preview window for this position, if still showing it."
  (pcase my/magit--preview
    (`(,pos ,tick ,window ,buffer)
     (and (= pos (point))
          (= tick (buffer-chars-modified-tick))
          (window-live-p window)
          (eq (window-frame window) (selected-frame))
          (eq (window-buffer window) buffer)
          window))))

(defun my/magit--start-preview (window &optional keep-position)
  "Record WINDOW for this entry and start at the top unless KEEP-POSITION."
  (setq my/magit--preview
        (list (point) (buffer-chars-modified-tick) window (window-buffer window)))
  (unless keep-position
    (with-selected-window window
      (goto-char (point-min))
      (set-window-start window (point-min)))))

;;;###autoload
(defun my/magit/preview-revision (&optional backward)
  "Show the revision at point or scroll it by half a window.
Scroll backward on repeated requests if BACKWARD is non-nil."
  (interactive nil magit-mode)
  ;; Magit may already have updated the revision on idle.  Its scroll
  ;; callback alone cannot distinguish that from a repeated preview.
  (let* (shown existing
         (display magit-display-buffer-function)
         (magit-display-buffer-function
          (lambda (buffer) (setq shown (funcall display buffer)))))
    (magit-diff-show-or-scroll (lambda () (setq existing (selected-window))))
    (cond
     ((and existing (eq existing (my/magit--preview-window)))
      (with-selected-window existing
        ;; Preserve Magit's wraparound at either end of a revision.
        (condition-case nil
            (my/scroll-half-window backward)
          (end-of-buffer (goto-char (point-min)))
          (beginning-of-buffer (goto-char (point-max))))))
     ((or existing shown)
      (my/magit--start-preview (or existing shown))))))

;;;###autoload
(defun my/magit/preview-revision-backward ()
  "Show the revision at point or scroll it backward by half a window."
  (interactive nil magit-mode)
  (my/magit/preview-revision t))

;;;###autoload
(defun my/magit/preview-file (&optional backward)
  "Show the file or blob at point or scroll it by half a window.
Start at the top for file headings and at the corresponding line for
hunks.  Scroll backward on repeated requests if BACKWARD is non-nil."
  (interactive nil magit-mode)
  (if-let* ((window (my/magit--preview-window)))
      (with-selected-window window
        (my/scroll-half-window backward))
    (let ((hunk (magit-section-match 'magit-hunk-section))
          (window (save-selected-window
                    (magit-diff-visit-file t)
                    (selected-window))))
      (my/magit--start-preview window hunk))))

;;;###autoload
(defun my/magit/preview-file-backward ()
  "Show the file or blob at point or scroll it backward by half a window."
  (interactive nil magit-mode)
  (my/magit/preview-file t))

(provide 'my-magit)

;;; my-magit.el ends here
