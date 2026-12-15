;;; my-neotree.el --- NeoTree navigation, expansion and previews  -*- lexical-binding: t; -*-

;; Copyright (C) 2026 Miguel Guedes

;; Author: Miguel Guedes <miguel.a.guedes@gmail.com>
;; Keywords: files
;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Code:

(require 'cl-lib)

(declare-function my/scroll-half-window "my-window" (&optional backward))

(defvar my/neotree-expansion-exclusions)
(defvar neo-buffer--expanded-node-list)
(defvar neo-buffer--show-hidden-file-p)
(defvar neo-buffer--start-node)
(defvar neo-click-changes-root)

(declare-function neo-buffer--expanded-node-p "neotree" (node))
(declare-function neo-buffer--get-filename-current-line "neotree" (&optional default))
(declare-function neo-buffer--get-nodes "neotree" (path))
(declare-function neo-buffer--refresh "neotree" (save-pos-p &optional non-neotree-buffer))
(declare-function neo-filepath-hidden-p "neotree" (node))
(declare-function neotree-change-root "neotree" ())
(declare-function neotree-dir "neotree" (path))
(declare-function neotree-find "neotree" (&optional path default-path))
(declare-function neotree-hidden-file-toggle "neotree" ())
(declare-function neotree-quick-look "neotree" (&optional arg))

;;; Navigation

(defun my/neotree--current-file ()
  "Return the file visited by the current buffer or signal a user error."
  (or (buffer-file-name (buffer-base-buffer))
      (user-error "Current buffer is not visiting a file")))

;;;###autoload
(defun my/neotree-find-file ()
  "Focus NeoTree on the current buffer's file.
Show hidden nodes if necessary to reveal the file."
  (interactive)
  (let ((file (my/neotree--current-file)))
    (unless (file-exists-p file)
      (user-error "File does not exist: %s" file))
    (neotree-find file)
    (when (and (not neo-buffer--show-hidden-file-p)
               (not (equal file (neo-buffer--get-filename-current-line)))
               (seq-some #'neo-filepath-hidden-p
                         (file-name-split
                          (file-relative-name file neo-buffer--start-node))))
      (neotree-hidden-file-toggle)
      (neotree-find file))
    ;; NeoTree pushes every ancestor on each lookup, even when already open.
    (setq-local neo-buffer--expanded-node-list
                (delete-dups neo-buffer--expanded-node-list))))

;;;###autoload
(defun my/neotree-find-repository ()
  "Focus NeoTree at the repository root of the current buffer's file."
  (interactive)
  ;; Ask about the containing directory so untracked files work too.
  (let* ((default-directory (file-name-directory (my/neotree--current-file)))
         (backend (vc-responsible-backend default-directory t))
         (root (and backend (vc-root-dir backend))))
    (unless root
      (user-error "No repository found for the current file"))
    (neotree-dir root)))

;;; Recursive expansion

(defun my/neotree--expansion-paths (root)
  "Return ROOT and the visible directories to expand below it."
  (let (paths)
    (named-let visit ((dir root) (ancestors nil))
      ;; Stop symlink cycles without suppressing links in sibling branches.
      (let ((target (file-truename dir)))
        (unless (member target ancestors)
          (push dir paths)
          (dolist (child (car (neo-buffer--get-nodes dir)))
            (unless (member (file-name-nondirectory child)
                            my/neotree-expansion-exclusions)
              (visit child (cons target ancestors)))))))
    paths))

;;;###autoload
(defun my/neotree-toggle-recursive (dir &optional _arg)
  "Toggle DIR recursively, respecting `my/neotree-expansion-exclusions'."
  (if neo-click-changes-root
      (neotree-change-root)
    ;; Replace the subtree's state so collapsing needs no directory walk
    ;; and previously opened exclusions stay folded on re-expansion.
    (let ((prefix (file-name-as-directory dir))
          (paths (unless (neo-buffer--expanded-node-p dir)
                   (my/neotree--expansion-paths dir))))
      (setq-local neo-buffer--expanded-node-list
                  (nconc paths
                         (seq-remove (lambda (path)
                                       (or (equal path dir)
                                           (string-prefix-p prefix path)))
                                     neo-buffer--expanded-node-list))))
    (neo-buffer--refresh t)))

;;; File previews

(cl-defstruct (my/neotree--view (:constructor my/neotree--make-view))
  file window buffer use-time created position)

(defvar-local my/neotree--preview nil
  "Active file preview in this NeoTree buffer, or nil.")

(defun my/neotree--preview-window ()
  "Return the preview window while it still belongs to NeoTree."
  (when-let* ((preview my/neotree--preview)
              (window (my/neotree--view-window preview)))
    ;; RET or selecting the preview takes ownership of the window.
    ;; Scrolling with `with-selected-window' leaves its use time alone.
    (and (window-live-p window)
         (eq (window-buffer window) (my/neotree--view-buffer preview))
         (= (window-use-time window) (my/neotree--view-use-time preview))
         window)))

(defun my/neotree--discard-preview-buffer (buffer)
  "Kill BUFFER if it is live, unmodified and undisplayed."
  (when (and (buffer-live-p buffer)
             (not (buffer-modified-p buffer))
             (not (get-buffer-window buffer t)))
    (kill-buffer buffer)))

(defun my/neotree--dismiss-preview ()
  "Restore the previous view and release an untouched preview buffer."
  (let ((preview my/neotree--preview)
        (window (my/neotree--preview-window)))
    (setq my/neotree--preview nil)
    (remove-hook 'post-command-hook #'my/neotree--check-preview t)
    (remove-hook 'pre-command-hook #'my/neotree--before-quit t)
    (remove-hook 'kill-buffer-hook #'my/neotree--dismiss-preview t)
    (when window
      (if-let* ((position (my/neotree--view-position preview)))
          ;; The file was already on display before the first SPC.
          (progn
            (set-window-point window (cdr position))
            (set-window-start window (car position)))
        (quit-restore-window window))
      (when (my/neotree--view-created preview)
        (my/neotree--discard-preview-buffer
         (my/neotree--view-buffer preview))))))

(defun my/neotree--before-quit ()
  "Dismiss the preview before the NeoTree window disappears."
  (when (memq this-command '(neotree-hide neotree-toggle))
    (my/neotree--dismiss-preview)))

(defun my/neotree--check-preview ()
  "Return the current node's preview window, dismissing any stale preview."
  (when my/neotree--preview
    (let ((window (my/neotree--preview-window)))
      (if (and window (equal (my/neotree--view-file my/neotree--preview)
                             (neo-buffer--get-filename-current-line)))
          window
        (my/neotree--dismiss-preview)
        nil))))

(defun my/neotree--show-preview (file)
  "Display FILE without selecting its window."
  (let* ((before (buffer-list))
         (buffer (find-file-noselect file))
         (created (not (memq buffer before)))
         ready)
    (unwind-protect
        (let* ((visible (get-buffer-window buffer))
               (window (or visible
                           (display-buffer buffer '(display-buffer-use-some-window
                                                    (some-window . mru)
                                                    (inhibit-same-window . t))))))
          (unless window
            (user-error "No window available for preview"))
          (setq my/neotree--preview
                (my/neotree--make-view
                 :file file :window window :buffer buffer
                 :use-time (window-use-time window) :created created
                 :position (when visible
                             (cons (window-start window) (window-point window)))))
          (add-hook 'post-command-hook #'my/neotree--check-preview nil t)
          (add-hook 'pre-command-hook #'my/neotree--before-quit nil t)
          (add-hook 'kill-buffer-hook #'my/neotree--dismiss-preview nil t)
          (setq ready t))
      (unless ready
        (cond (my/neotree--preview (my/neotree--dismiss-preview))
              (created (my/neotree--discard-preview-buffer buffer)))))))

;;;###autoload
(defun my/neotree-preview (&optional backward)
  "Preview the file at point or scroll its preview forward half a window.
With BACKWARD non-nil, scroll backward.  Keep focus in NeoTree.
On directories, retain the usual toggle and backward scroll commands."
  (interactive nil neotree-mode)
  (if-let* ((window (my/neotree--check-preview)))
      (with-selected-window window
        (my/scroll-half-window backward))
    (let ((file (neo-buffer--get-filename-current-line)))
      (cond ((and file (not (file-directory-p file)))
             (my/neotree--show-preview file))
            (backward (scroll-down-command))
            (t (neotree-quick-look current-prefix-arg))))))

;;;###autoload
(defun my/neotree-preview-backward ()
  "Preview the file at point or scroll its preview backward half a window."
  (interactive nil neotree-mode)
  (my/neotree-preview t))

(provide 'my-neotree)

;;; my-neotree.el ends here
