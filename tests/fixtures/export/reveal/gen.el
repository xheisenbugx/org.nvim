;;; gen.el --- the .html files of this directory, written by ox-reveal  -*- lexical-binding: nil; -*-
;;
;; OX_REVEAL_DIR=~/src/org-reveal emacs --batch -Q -l gen.el
;;
;; Run it from this directory. Each FILE.org is exported as
;; org-reveal-export-to-html does (FILE_client.html too with multiplexing);
;; config.org with the variables set below, mirrored in
;; tests/spec/export_reveal_spec.lua, and subtree.org with
;; org-reveal-export-current-subtree on its "Exported" heading.
(add-to-list 'load-path (getenv "OX_REVEAL_DIR"))
(require 'ox-reveal)
(setq user-full-name "Jane Doe" user-mail-address "jane@example.com"
      make-backup-files nil)
(defun gen (file &optional subtree)
  (with-current-buffer (find-file-noselect file)
    (if (not subtree)
        (org-reveal-export-to-html)
      (re-search-forward subtree)
      (org-reveal-export-current-subtree))
    (kill-buffer)))
;; ox-reveal remembers the reveal.js version it finds: forget it each time
(dolist (file '("basic.org" "legacy.org" "multiplex.org" "single/single.org"))
  (setq org-reveal-reveal-js-version nil)
  (gen file))
(setq org-reveal-reveal-js-version nil)
(gen "subtree.org" "^\\* Exported")
(let ((org-reveal-root "https://example.com/reveal")
      (org-reveal-reveal-js-version 4)
      (org-reveal-hlevel 2)
      (org-reveal-title-slide nil)
      (org-reveal-theme "night")
      (org-reveal-plugins '(highlight zoom CopyCode))
      (org-reveal-external-plugins '((CopyCode . ("https://example.com/copycode.js"))))
      (org-reveal-extra-script-src '("after.js"))
      (org-reveal-extra-script "console.log(1);")
      (org-reveal-default-frag-style "grow")
      (org-reveal-slide-id-head "s-")
      (org-reveal-ignore-speaker-notes t)
      (org-reveal-klipsify-src t))
  (gen "config.org"))
(princ (format "org %s, emacs %s\n" (org-version) emacs-version))
