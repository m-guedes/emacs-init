;;; init-git-commit.el --- Configure git-commit  -*- lexical-binding: t; -*-

;; Copyright (C) 2026 Miguel Guedes

;; Author: Miguel Guedes <miguel.a.guedes@gmail.com>
;; Keywords: tools
;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Code:

(defvar git-commit-need-summary-line)   ; Defined by git-commit.
(declare-function dabbrev-capf "dabbrev" ())

(defgroup init/git-commit nil
  "Customisations for `git-commit'."
  :group 'init
  :prefix "init/git-commit/")

(defcustom init/git-commit/irregularity-regexps '("^[ \t]*irregularit")
  "Regexps identifying irregularities in commit messages.
Matching ignores case.  An empty list disables irregularity detection."
  :group 'init/git-commit
  :type '(repeat regexp))

(defun my/git-commit/summary-paragraph-p ()
  "Return non-nil if the paragraph at point holds the summary line."
  (and git-commit-need-summary-line
       (save-excursion
         (fill-forward-paragraph 1)
         (fill-forward-paragraph -1)
         (skip-chars-forward " \t\n")
         (= (line-beginning-position) 1))))

(defun my/git-commit/fill-paragraphs (beg end)
  "Fill each paragraph between BEG and END as \\[fill-paragraph] would.
The summary line is left alone, as `git-commit-setup-auto-fill' does."
  (save-excursion
    (let ((end (copy-marker end)))
      (goto-char beg)
      ;; Step into each paragraph first: from a blank line between paragraphs,
      ;; `log-edit-fill-entry' fills the previous one.
      (while (progn (skip-chars-forward " \t\n" end)
                    (< (point) end))
        (unless (my/git-commit/summary-paragraph-p)
          (fill-paragraph))
        (forward-paragraph))
      (set-marker end nil))))

(defun my/git-commit/irregularity-p (&optional beg end)
  "Return the beginning of the first line matching an irregularity regexp.
Search `init/git-commit/irregularity-regexps' case-insensitively between
BEG and END, defaulting to the accessible buffer bounds.  Return nil if
none match.  Preserve point and match data."
  (save-match-data
    (save-excursion
      (let ((case-fold-search t)
            (beg (or beg (point-min)))
            start)
        (dolist (regexp init/git-commit/irregularity-regexps)
          (goto-char beg)
          (when (re-search-forward regexp end t)
            (setq start (if start
                            (min start (match-beginning 0))
                          (match-beginning 0)))))
        (when start
          (goto-char start)
          (line-beginning-position))))))

(defun my/git-commit/check-irregularity (force)
  "Ask before finishing a commit containing an irregularity line.
Return non-nil to proceed, or nil to keep editing.  A non-nil FORCE
skips the check, as for other commit finish queries."
  (or force
      (not (my/git-commit/irregularity-p))
      (y-or-n-p "Commit message contains irregularities.  Commit anyway? ")))

(defun my/git-commit/yank-and-fill (&optional arg)
  "Yank as `yank' does with ARG, then fill each yanked paragraph.
Select the first yanked paragraph matching an irregularity regexp
from `init/git-commit/irregularity-regexps', ignoring case.
The fill is undone separately, so \\[undo] once restores the text as yanked."
  (interactive "*P")
  (yank arg)
  (undo-boundary)
  (my/git-commit/fill-paragraphs (min (point) (mark t)) (max (point) (mark t)))
  (let ((beg (min (point) (mark t)))
        (end (max (point) (mark t))))
    (when-let* ((start (my/git-commit/irregularity-p beg end)))
      (goto-char start)
      (push-mark (min end (save-excursion (forward-paragraph) (point))) t t)
      (setq deactivate-mark nil))))

(defun my/git-commit/remove-dabbrev-capf ()
  "Remove `dabbrev-capf' from this buffer's completion functions.
Magit's `git-commit-setup-capf' adds it so that `complete-symbol' can
offer words from the buffer, which with \"--verbose\" includes the diff.
Corfu's auto completion queries it as you type, and since nearly every
prefix matches some word in the message, the comments or the diff, a
popup appears on almost every word of prose.

Only `dabbrev-capf' is removed, rather than `git-commit-setup-capf'
from `git-commit-setup-hook', so any other completion function Magit
adds is kept, and if Magit stops adding this one, nothing happens.
\\[dabbrev-expand] still completes words from the buffer on demand."
  (remove-hook 'completion-at-point-functions #'dabbrev-capf t))

(use-package git-commit
  :ensure magit
  :init
  ;; Selection replacement runs before the command, so wrappers need this too.
  (put 'my/git-commit/yank-and-fill 'delete-selection 'yank)
  :config
  (add-hook 'git-commit-finish-query-functions #'my/git-commit/check-irregularity)
  ;; Depth 90 runs it after `git-commit-setup-capf'.
  (add-hook 'git-commit-setup-hook #'my/git-commit/remove-dabbrev-capf 90)
  :bind (:map git-commit-mode-map
              ([remap yank] . my/git-commit/yank-and-fill)))

(provide 'init-git-commit)

;;; init-git-commit.el ends here
