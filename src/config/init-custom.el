;;; init-custom.el --- Shared customization groups and defaults  -*- lexical-binding: t; -*-

;; Copyright (C) 2015-2026 Miguel Guedes

;; Author: Miguel Guedes <miguel.a.guedes@gmail.com>
;; Keywords: tools
;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Code:

(defgroup init nil
  "Personal Emacs configuration.")

(defgroup init/editing '((fill-column custom-variable))
  "Text editing and movement."
  :group 'init)

(defcustom init/defaults/fill-column/narrow 80
  "Fill column set when entering Emacs Lisp or Lisp mode."
  :type 'integer
  :group 'init/editing)

;; The User Lisp autoloads register lazy options with Custom, but group
;; membership would otherwise wait until the defining library loads.
(defgroup init/windows '((my/preview-scroll-size custom-variable))
  "Window layout and scrolling."
  :group 'init)

(defgroup init/programming nil
  "Programming tools and language modes."
  :group 'init)

(defgroup init/navigation '((my/root-tramp-methods custom-variable))
  "File and repository navigation."
  :group 'init)

(provide 'init-custom)

;;; init-custom.el ends here
