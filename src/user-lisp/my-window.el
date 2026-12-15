;;; my-window.el --- Window utilities  -*- lexical-binding: t; -*-

;; Copyright (C) 2014-2026 Miguel Guedes

;; Author: Miguel Guedes <miguel.a.guedes@gmail.com>
;; Keywords: windows
;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Code:

;; Configuration loads after this file is compiled.
(defvar init/defaults/fill-column)

;; The following disabled as it was identified as the cause of strange
;; behaviour in Emacs 26 whereby opening a file would never occur in the active
;; window.
;; --
;; Note: I have no idea what the following does.
;; (defadvice pop-to-buffer (before cancel-other-window first)
;;   (ad-set-arg 1 nil))
;;
;; (ad-activate 'pop-to-buffer)

;;;###autoload
(defcustom my/preview-scroll-size 'half
  "How far to scroll Magit and NeoTree previews.
With `half', scroll half the window's text height.  With `full', use
Emacs page scrolling, which respects `next-screen-context-lines'."
  :type '(choice (const :tag "Half window" half)
                 (const :tag "Full page" full))
  :group 'windows)

;;;###autoload
(defun my/toggle-preview-scroll-size ()
  "Switch between half-window and full-page preview scrolling for this session."
  (interactive)
  (setopt my/preview-scroll-size
          (if (eq my/preview-scroll-size 'half) 'full 'half))
  (message "Preview scrolling: %s"
           (if (eq my/preview-scroll-size 'half) "half window" "full page")))

;;;###autoload
(defun my/scroll-preview (&optional backward)
  "Scroll the selected window forward according to `my/preview-scroll-size'.
Scroll backward instead if BACKWARD is non-nil."
  (interactive)
  (let ((lines (when (eq my/preview-scroll-size 'half)
                 (max 1 (/ (window-body-height) 2)))))
    (if backward (scroll-down-command lines) (scroll-up-command lines))))

;;;###autoload
(defun my/scroll-preview-backward ()
  "Scroll the selected window backward according to `my/preview-scroll-size'."
  (interactive)
  (my/scroll-preview t))

;;;###autoload
(defun my/other-previous-window (count &optional all-frames)
  "Select previous window in inverse cyclic ordering of windows.
COUNT specifies the number of windows to skip, starting with the
selected window, before making the selection.  If COUNT is
positive, skip COUNT backwards.  If COUNT is negative, skip COUNT
forwards.  In an interactive call, COUNT is the numeric prefix
argument.  If ALL-FRAMES is non-nill, window will be picked from
all currently active frames."
  (interactive "p")
  (other-window (* count -1) all-frames))

;;;###autoload
(defun my/rearrange-desktop ()
  "Rearrange the desktop.
Rearrange the desktop by creating as many windows as possible
that hold at least 85 characters.  Acts on the current frame
only."
  (interactive)
  (dotimes (_ (- (length (window-list)) 1))
    (delete-window (cadr (window-list))))
  (let* ((length (+ (or fill-column init/defaults/fill-column) 6))
         (count (- (/ (frame-width) length) 1))
         (buffers (buffer-list))
         (num-buffers (length buffers))
         (current-buffer 0))
    (dotimes (_ count)
      (split-window-right))
    (balance-windows)
    (dotimes (_ (1+ count))
        (while (and (< current-buffer num-buffers)
                    (not (buffer-file-name (nth current-buffer buffers))))
          (setq current-buffer (1+ current-buffer)))
        (when (< current-buffer num-buffers)
          (set-window-buffer (selected-window) (nth current-buffer buffers))
          (setq current-buffer (1+ current-buffer)))
        (other-window 1))))

(provide 'my-window)

;;; my-window.el ends here
