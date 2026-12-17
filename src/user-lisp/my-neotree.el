;;; my-neotree.el --- NeoTree navigation, expansion and previews  -*- lexical-binding: t; -*-

;; Copyright (C) 2026 Miguel Guedes

;; Author: Miguel Guedes <miguel.a.guedes@gmail.com>
;; Keywords: files
;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Code:

(require 'cl-lib)

(declare-function my/scroll-preview "my-window" (&optional backward))

(defvar my/neotree-expansion-exclusions)
(defvar my/neotree-unity-expansion-exclusions)
(defvar neo-buffer--expanded-node-list)
(defvar neo-buffer--node-list)
(defvar neo-buffer--show-hidden-file-p)
(defvar neo-buffer--start-node)
(defvar neo-click-changes-root)
(defvar neo-enter-hook)
(defvar neo-hidden-regexp-list)

(declare-function neo-buffer--execute "neotree" (arg &optional file-fn dir-fn))
(declare-function neo-buffer--expanded-node-p "neotree" (node))
(declare-function neo-buffer--get-filename-current-line "neotree" (&optional default))
(declare-function neo-buffer--get-nodes "neotree" (path))
(declare-function neo-buffer--refresh "neotree" (save-pos-p &optional non-neotree-buffer))
(declare-function neo-filepath-hidden-p "neotree" (node))
(declare-function neo-global--select-window "neotree" ())
(declare-function neotree-change-root "neotree" ())
(declare-function neotree-dir "neotree" (path))
(declare-function neotree-find "neotree" (&optional path default-path))
(declare-function neotree-hidden-file-toggle "neotree" ())
(declare-function neotree-quick-look "neotree" (&optional arg))

(defconst my/neotree--unity-meta-regexp "\\.meta\\'")

(defvar-local my/neotree--unity-directories nil
  "Hash table of directories recursively expanded with Unity filtering.")

(defun my/neotree--unity-filtered-p (dir)
  "Return non-nil if DIR is subject to Unity filtering in this buffer."
  (and my/neotree--unity-directories
       (gethash (directory-file-name dir) my/neotree--unity-directories)))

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
               (or (and (my/neotree--unity-filtered-p (file-name-directory file))
                        (string-match-p my/neotree--unity-meta-regexp file))
                   (seq-some #'neo-filepath-hidden-p
                             (file-name-split
                              (file-relative-name file neo-buffer--start-node)))))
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

;;;###autoload
(defun my/neotree-change-root-at-point ()
  "Prompt for a NeoTree root, defaulting to the directory at point.
On a file node, default to its containing directory."
  (interactive nil neotree-mode)
  (let* ((node (neo-buffer--get-filename-current-line neo-buffer--start-node))
         (dir (cond ((null node) default-directory)
                    ((file-directory-p node) (file-name-as-directory node))
                    (t (file-name-directory node)))))
    (neotree-dir (read-directory-name "Directory: " dir dir t))))

;;; Recursive expansion

(defun my/neotree--unity-root-p (dir)
  "Return non-nil if DIR contains Unity's project version file."
  (file-regular-p (expand-file-name "ProjectSettings/ProjectVersion.txt" dir)))

;;;###autoload
(defun my/neotree-filter-unity-nodes (get-nodes dir)
  "Call GET-NODES on DIR with Unity metadata treated as hidden where applicable."
  ;; NeoTree's hidden regexps match basenames, so bind them per listing.
  (if (my/neotree--unity-filtered-p dir)
      (let ((neo-hidden-regexp-list
             (cons my/neotree--unity-meta-regexp neo-hidden-regexp-list)))
        (funcall get-nodes dir))
    (funcall get-nodes dir)))

(defun my/neotree--expansion-paths (root)
  "Return ROOT and its visible descendants to expand.
Record Unity directories in `my/neotree--unity-directories'."
  (let ((project (locate-dominating-file root #'my/neotree--unity-root-p))
        paths)
    (named-let visit ((dir root)
                      (ancestors nil)
                      ;; `locate-dominating-file' can abbreviate the home prefix.
                      (unity-root (and project
                                       (directory-file-name (expand-file-name project)))))
      ;; Stop symlink cycles without suppressing links in sibling branches.
      (let ((target (file-truename dir)))
        (unless (member target ancestors)
          (when (and (null unity-root) (my/neotree--unity-root-p dir))
            (setq unity-root (directory-file-name dir)))
          (when unity-root
            (puthash (directory-file-name dir) t my/neotree--unity-directories))
          (push dir paths)
          (let ((exclusions (if (equal (directory-file-name dir) unity-root)
                                (append my/neotree-unity-expansion-exclusions
                                        my/neotree-expansion-exclusions)
                              my/neotree-expansion-exclusions)))
            (dolist (child (car (neo-buffer--get-nodes dir)))
              (unless (member (file-name-nondirectory child) exclusions)
                (visit child (cons target ancestors) unity-root)))))))
    paths))

;;;###autoload
(defun my/neotree-toggle-recursive (dir &optional _arg)
  "Toggle DIR recursively, respecting the NeoTree expansion exclusions.
Treat Unity .meta files as hidden in recursively expanded Unity directories."
  (if neo-click-changes-root
      (neotree-change-root)
    ;; Replace the subtree's state so collapsing needs no directory walk
    ;; and previously opened exclusions stay folded on re-expansion.
    (let* ((root (directory-file-name dir))
           (prefix (file-name-as-directory root))
           (directories (make-hash-table :test #'equal))
           (paths (unless (neo-buffer--expanded-node-p dir)
                    (let ((my/neotree--unity-directories directories))
                      (my/neotree--expansion-paths dir)))))
      (cl-flet ((in-subtree-p (path)
                  (or (equal path root) (string-prefix-p prefix path))))
        (when my/neotree--unity-directories
          (maphash (lambda (path hidden)
                     (unless (in-subtree-p path)
                       (puthash path hidden directories)))
                   my/neotree--unity-directories))
        (setq-local my/neotree--unity-directories
                    (unless (hash-table-empty-p directories) directories))
        (setq-local neo-buffer--expanded-node-list
                    (nconc paths (seq-remove #'in-subtree-p
                                             neo-buffer--expanded-node-list)))))
    (neo-buffer--refresh t)))

;;;###autoload
(defun my/neotree-toggle-recursive-at-point (&optional arg)
  "Toggle recursive expansion of the directory node at point."
  (interactive "P" neotree-mode)
  (neo-global--select-window)
  ;; The root is listed in NeoTree's model even when its header has no button.
  (if (and (not neo-click-changes-root)
           neo-buffer--start-node
           (equal (seq-position neo-buffer--node-list neo-buffer--start-node)
                  (1- (line-number-at-pos))))
      (progn
        (my/neotree-toggle-recursive neo-buffer--start-node arg)
        (run-hook-with-args 'neo-enter-hook 'directory neo-buffer--start-node arg))
    (neo-buffer--execute arg #'ignore #'my/neotree-toggle-recursive)))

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
  "Preview the file at point or scroll its preview forward.
With BACKWARD non-nil, scroll backward.  Keep focus in NeoTree.
On directories, retain the usual toggle and backward scroll commands."
  (interactive nil neotree-mode)
  (if-let* ((window (my/neotree--check-preview)))
      (with-selected-window window
        (my/scroll-preview backward))
    (let ((file (neo-buffer--get-filename-current-line)))
      (cond ((and file (not (file-directory-p file)))
             (my/neotree--show-preview file))
            (backward (scroll-down-command))
            (t (neotree-quick-look current-prefix-arg))))))

;;;###autoload
(defun my/neotree-preview-backward ()
  "Preview the file at point or scroll its preview backward."
  (interactive nil neotree-mode)
  (my/neotree-preview t))

(provide 'my-neotree)

;;; my-neotree.el ends here
