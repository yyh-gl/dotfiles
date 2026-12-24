;;; -*- lexical-binding: t; -*-
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; ▼ Basic Features
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
(setq inhibit-startup-screen t)
(setq confirm-kill-processes nil)
(setq make-backup-files nil)
(setq auto-save-default nil)
(setq require-final-newline t)
(delete-selection-mode 1)
(global-display-line-numbers-mode 1)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; ▼ Packages
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; パッケージはNix（nix/home/emacs.nix の extraPackages）で入れる。MELPAからは取得しない。
;; Package Management
(require 'use-package)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; ▼ Related Config Imports
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;; lang/ is deliberately kept off `load-path' and loaded by absolute path:
;; a lang/nix.el on `load-path' would shadow nix-mode's own nix.el.
(dolist (lang '("go" "typescript" "kotlin" "java" "vue" "json2" "yaml" "nix"))
  (load (expand-file-name (concat "lang/" lang) user-emacs-directory)
        nil 'nomessage))

;; Auto Complete
(use-package company
  :hook (after-init . global-company-mode))

;; Git
(use-package magit
  :bind ("C-x g" . magit-status))

;; Project Management
(use-package projectile
  :defer t
  :bind ("C-x f" . projectile-find-file)
  :config (projectile-mode +1))

;; Extend Selection
(use-package expand-region
  :bind ("C-M-w" . er/expand-region))

;; File Tree
(use-package neotree
  :bind ("C-\\" . neotree-toggle))

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; ▼ Key Bindings
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
(global-set-key (kbd "C-u")
                (lambda ()
                  (interactive)
                  (kill-region (line-beginning-position) (point))))
(global-set-key (kbd "C-'")   #'xref-find-definitions)
(global-set-key (kbd "C-;")   #'xref-find-references)
(global-set-key (kbd "C-M-;") #'eglot-find-implementation)
(defvar my--switch-to-grep-buffer nil)
(add-hook 'projectile-grep-finished-hook
          (lambda ()
            (when my--switch-to-grep-buffer
              (setq my--switch-to-grep-buffer nil)
              (let ((buf (cl-find-if
                          (lambda (b) (string-match-p "\\*grep" (buffer-name b)))
                          (buffer-list))))
                (when buf (pop-to-buffer buf))))))
(global-set-key (kbd "C-S-f")
                (lambda ()
                  (interactive)
                  (setq my--switch-to-grep-buffer t)
                  (call-interactively #'projectile-grep)))
(unless (display-graphic-p)
  (define-key key-translation-map "\e[102;6u" (kbd "C-S-f"))
  (define-key key-translation-map "\e[70;6u"  (kbd "C-S-f"))
  ;; Rexのkitty keyboard protocol対応により
  ;; 曖昧なキーがCSI u形式(ESC[<keycode>;<modifier>u)で送られてくる。
  ;; Emacsはこの形式を解釈できないため、key-translation-mapで元のキーへ変換する。
  (define-key key-translation-map "\e[109;5u" (kbd "C-m"))
  (define-key key-translation-map "\e[120;5u" (kbd "C-x"))
  (when (eq system-type 'darwin)
    (setq interprogram-paste-function
          (lambda ()
            ;; Return nil when nothing new was copied outside Emacs; otherwise
            ;; every yank pushes a duplicate onto `kill-ring' and breaks M-y.
            (let ((text (shell-command-to-string "pbpaste")))
              (unless (or (string= text "") (equal text (car kill-ring)))
                text))))
    (setq interprogram-cut-function
          (lambda (text &optional _push)
            (with-temp-buffer
              (insert text)
              (call-process-region (point-min) (point-max) "pbcopy"))))))
(with-eval-after-load 'grep
  (define-key grep-mode-map (kbd "C-g") #'quit-window))
(with-eval-after-load 'compile
  (define-key compilation-button-map (kbd "RET")
    (lambda ()
      (interactive)
      (let ((buf (when (derived-mode-p 'grep-mode) (current-buffer))))
        (compile-goto-error)
        (when buf
          (let ((win (get-buffer-window buf))
                (kill-buffer-query-functions nil))
            (when win
              (quit-window t win))))))))
(with-eval-after-load 'xref
  (define-key xref--xref-buffer-mode-map (kbd "C-g") #'quit-window))
(setq xref-prompt-for-identifier
      '(not xref-find-definitions
            xref-find-definitions-other-window
            xref-find-definitions-other-frame
            xref-find-references))
(keyboard-translate ?\C-h ?\C-?)
(global-set-key (kbd "M-g")   #'goto-line)
(global-set-key (kbd "C-v")
                (lambda ()
                  (interactive)
                  (condition-case nil
                      (scroll-up-command)
                    (end-of-buffer (goto-char (point-max))))))
(global-set-key (kbd "M-v")
                (lambda ()
                  (interactive)
                  (condition-case nil
                      (scroll-down-command)
                    (beginning-of-buffer (goto-char (point-min))))))
;; Surround active region with the typed character, otherwise self-insert
(defun my-surround-or-self-insert (n)
  (interactive "p")
  (if (use-region-p)
      (let ((char (char-to-string last-command-event))
            (beg (region-beginning))
            (end (region-end)))
        (goto-char end)
        (insert char)
        (goto-char beg)
        (insert char)
        (set-mark (1+ beg))
        (goto-char (1+ end)))
    (self-insert-command n)))
(global-set-key (kbd "\"") #'my-surround-or-self-insert)
(global-set-key (kbd "'")  #'my-surround-or-self-insert)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; ▼ Hooks
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
(add-hook 'xref-after-jump-hook
          (lambda ()
            (let ((buf (get-buffer "*xref*")))
              (when buf (delete-windows-on buf)))))

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; ▼ Auto Generated Configs
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
(custom-set-variables
 ;; custom-set-variables was added by Custom.
 ;; If you edit it by hand, you could mess it up, so be careful.
 ;; Your init file should contain only one such instance.
 ;; If there is more than one, they won't work right.
 )
(custom-set-faces
 ;; custom-set-faces was added by Custom.
 ;; If you edit it by hand, you could mess it up, so be careful.
 ;; Your init file should contain only one such instance.
 ;; If there is more than one, they won't work right.
 )
