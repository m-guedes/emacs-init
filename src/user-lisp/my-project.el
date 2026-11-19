;;; my-project.el --- Project utilities  -*- lexical-binding: t; -*-

;; Copyright (C) 2026 Miguel Guedes

;; Author: Miguel Guedes <miguel.a.guedes@gmail.com>
;; Keywords: tools
;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Code:

(require 'project)

(defun my/project--other-predicate (project)
  "Return a `project-prompter' predicate that rejects PROJECT.
The predicate takes a root directory or a project list entry (ROOT) and
matches PROJECT's root as `project-root' returns it or as the project
list stores it."
  (let* ((root (file-name-as-directory (project-root project)))
         (roots (list root (abbreviate-file-name root))))
    ;; Compare strings only: the list may hold remote roots, and expanding
    ;; those can open a connection.
    (lambda (choice &optional _)
      (not (member (file-name-as-directory (or (car-safe choice) choice))
                   roots)))))

;;;###autoload
(defun my/project-switch-project (dir)
  "Switch to project DIR with `project-switch-project'.
Interactively, prompt with `project-prompter' for a project other than
the current one; the default prompter lists the most recently used
first.  Before switching, mark the current project as used so that the
next prompt lists it first."
  (interactive
   (let ((current (project-current)))
     (list (funcall project-prompter nil
                    (and current (my/project--other-predicate current))))))
  (when-let* ((current (project-current)))
    ;; `project-switch-project' moves DIR in front and saves the list.
    (project-remember-project current t))
  (project-switch-project dir))

(provide 'my-project)

;;; my-project.el ends here
