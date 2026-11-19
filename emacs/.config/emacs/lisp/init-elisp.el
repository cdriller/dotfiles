;;; init-elisp.el --- Emacs Lisp editing, for working on this config -*- lexical-binding: t; -*-

;;; Commentary:
;; Flymake + completion + help + macro-expansion support for editing
;; and maintaining this very configuration.

;;; Code:

(use-package elisp-mode
  :ensure nil
  :hook (emacs-lisp-mode . flymake-mode)
  :config
  ;; Wichtig für die Config: sonst meckert der Byte-Compiler über
  ;; Pakete, die er nicht findet
  (setq elisp-flymake-byte-compile-load-path load-path))

(use-package corfu
  :ensure t
  :init (global-corfu-mode))

(use-package helpful
  :ensure t
  :bind (([remap describe-function] . helpful-callable)
         ([remap describe-variable] . helpful-variable)
         ([remap describe-key]      . helpful-key)
         ("C-c C-d" . helpful-at-point)))

(use-package macrostep               ; Makros inline expandieren (super für use-package!)
  :ensure t
  :bind (:map emacs-lisp-mode-map ("C-c e" . macrostep-expand)))

(provide 'init-elisp)
;;; init-elisp.el ends here
