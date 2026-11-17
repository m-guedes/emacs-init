;;; init-all-the-icons-ibuffer.el --- Configure all-the-icons-ibuffer  -*- lexical-binding: t; -*-

;; Copyright (C) 2026 Miguel Guedes

;; Author: Miguel Guedes <miguel.a.guedes@gmail.com>
;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Code:

(use-package all-the-icons-ibuffer
  :hook (ibuffer-mode . all-the-icons-ibuffer-mode)
  :custom
  ;; Package default with a wider name column, so buffers without a file
  ;; remain identifiable.
  (all-the-icons-ibuffer-formats
   '((mark modified read-only locked
           " " (icon 2 2)
           (name 40 40 :left :elide)
           " " (size-h 9 -1 :right)
           " " (mode+ 16 16 :left :elide)
           " " filename-and-process+)
     (mark " " (name 40 -1) " " filename))))

(provide 'init-all-the-icons-ibuffer)

;;; init-all-the-icons-ibuffer.el ends here
