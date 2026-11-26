;;; init-format-all.el --- Configure format-all  -*- lexical-binding: t; -*-

;; Copyright (C) 2024-2026 Miguel Guedes

;; Author: Miguel Guedes <miguel.a.guedes@gmail.com>
;; Keywords: internal, tools
;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Code:

(require 'project)
(require 'subr-x)

(defun init/format-all/clang-format-in-project-p ()
  (when-let* ((proj   (project-current nil default-directory))
              (root   (file-name-as-directory (file-truename (project-root proj))))
              (cfgdir (locate-dominating-file default-directory ".clang-format"))
              (cfgdir (file-name-as-directory (file-truename cfgdir))))
    (file-in-directory-p cfgdir root)))

(defun init/format-all/csharpier-in-project-p ()
  "Return non-nil when the current C# file has a local CSharpier tool."
  (when-let* ((file buffer-file-name)
              ((not (file-remote-p file)))
              (directory (file-name-directory file))
              ((file-directory-p directory))
              (dotnet (executable-find "dotnet")))
    (let ((default-directory directory))
      (with-temp-buffer
        (when (eq 0 (call-process dotnet nil '(t nil) nil
                                  "tool" "list" "csharpier" "--local"))
          (goto-char (point-min))
          (let ((case-fold-search t))
            (re-search-forward "^csharpier[ \t]" nil t)))))))

(defun init/format-all/csharp-maybe-enable ()
  "Enable the formatter selected by the current C# project."
  (if-let* ((formatter (cond ((init/format-all/csharpier-in-project-p) 'csharpier-local)
                             ((init/format-all/clang-format-in-project-p) 'clang-format))))
      (progn
        (setq-local format-all-formatters `(("C#" ,formatter)))
        (format-all-mode 1))
    (format-all-mode -1)))

(use-package format-all
  :hook ((csharp-mode csharp-ts-mode) . init/format-all/csharp-maybe-enable)
  :config
  (define-format-all-formatter csharpier-local
    (:executable "dotnet")
    (:install "dotnet tool restore")
    (:languages "C#")
    (:features)
    (:format
     (pcase-let ((`(,output ,errors)
                  (format-all--buffer-easy executable "csharpier" "format"
                                           (when buffer-file-name
                                             (list "--stdin-path" buffer-file-name)))))
       ;; CSharpier returns empty stdout for ignored paths.
       (list (if (equal output "") t output) errors)))))

(provide 'init-format-all)

;;; init-format-all.el ends here
