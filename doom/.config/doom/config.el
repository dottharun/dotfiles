;;; $DOOMDIR/config.el -*- lexical-binding: t; -*-
;;
;; Ported from ~/dotfiles/nvim/.config/nvim/lua/tharun/{set,remap,autocmds}.lua
;; Doom's own SPC-leader layout is kept as is; only free keys are used for the
;; nvim-style leader binds. `SPC h b b' lists every binding, `SPC h k' explains
;; a key.

(setq user-full-name "Tharun")

;;; Looks -------------------------------------------------------------------
;; classic gruvbox (morhetz palette, not material), hard = bg0_h #1d2021.
;; variant must be set before the theme loads.
(setq doom-gruvbox-dark-variant "hard")
;; Iosevka Term, not plain Iosevka: arrows/symbols stay 1 cell wide, so
;; markdown/org tables line up. Aile is the proportional sibling (zen mode).
;; Fonts live in ~/.local/share/fonts/iosevka (v34.9.2, unhinted).
(setq doom-theme 'doom-gruvbox
      doom-font (font-spec :family "Iosevka Term" :size 17.0 :weight 'medium)
      doom-variable-pitch-font (font-spec :family "Iosevka Aile" :size 17.0)
      ;; Doom's symbol fallbacks are Segoe/Apple only; on Linux that leaves
      ;; Noto Color Emoji catching stray symbols (fat, double width).
      doom-symbol-font (font-spec :family "Noto Sans Symbols 2"))

;; Fallbacks for glyphs Iosevka lacks. CJK mono is exactly 2 Iosevka cells
;; wide, so mixed-script tables still align.
(add-hook! 'after-setting-font-hook
  (set-fontset-font t 'mathematical "Noto Sans Math")
  (set-fontset-font t 'symbol "Noto Sans Symbols" nil 'prepend) ; before emoji
  (dolist (script '(han kana hangul cjk-misc bopomofo))
    (set-fontset-font t script "Noto Sans Mono CJK JP"))
  (set-fontset-font t 'unicode "Noto Sans Mono" nil 'append)
  (set-fontset-font t 'unicode "Unifont" nil 'append))   ; last resort

;; markdown: show local/remote images inline (toggle: SPC m t i)
(after! markdown-mode
  (setq markdown-display-remote-images t
        markdown-max-image-size '(900 . 700)))

;; long-cell tables: draw a wrapped box table over the raw pipes, display only.
;; Editing a table reveals the source. Toggle: SPC m t t
(use-package! markdown-table-wrap-pretty
  :hook (markdown-mode . markdown-table-wrap-pretty-mode)
  :init
  ;; memq on major-mode, so every markdown variant is listed
  (setq markdown-table-wrap-pretty-default-on-major-modes
        '(markdown-mode gfm-mode markdown-view-mode gfm-view-mode))
  :config
  (map! :map markdown-mode-map
        :localleader "t t" #'markdown-table-wrap-pretty-toggle))

;; mermaid + gantt: ```mermaid fences render as images under the code, in
;; gfm-mode and gfm-view-mode alike. Overlays only, file untouched.
;; Toggle: SPC m t d.  Menu: SPC m D.  Errors land in *md-mermaid-live*.
;; mmdc lives in vite-plus; GUI Emacs may not inherit that PATH.
(let ((vp (expand-file-name "~/.local/share/vite-plus/bin")))
  (when (file-directory-p vp)
    (add-to-list 'exec-path vp)
    (setenv "PATH" (concat vp path-separator (getenv "PATH")))))

(defun +tharun/md-mermaid-maybe-h ()
  "Turn on live mermaid rendering only when the buffer has a mermaid fence."
  (when (save-excursion
          (goto-char (point-min))
          (re-search-forward "^[ \t]*```+[ \t]*mermaid" nil t))
    (md-mermaid-live-mode +1)
    ;; gfm-mode <-> gfm-view-mode re-runs this hook; drop old overlays first
    ;; so diagrams don't stack up.
    (add-hook 'change-major-mode-hook
              (lambda () (when md-mermaid-live-mode (md-mermaid-live-mode -1)))
              nil t)))

(use-package! md-mermaid-live
  :commands md-mermaid-live-mode
  :hook (markdown-mode . +tharun/md-mermaid-maybe-h)
  :init
  (setq md-mermaid-live-background "#1d2021"  ; gruvbox bg0_h
        md-mermaid-live-theme "dark"
        ;; nil = don't pass --width; mmdc 12 renamed it to --size and errors
        md-mermaid-live-width nil
        ;; keep rendered pngs out of repos (default is ./assets/mermaid)
        md-mermaid-live-assets-dir (expand-file-name "md-mermaid/" doom-cache-dir)
        md-mermaid-live-job-timeout 30.0          ; first chrome launch is slow
        md-mermaid-live-debug nil)
  (map! :after markdown-mode
        :map markdown-mode-map
        :localleader
        "t d" #'md-mermaid-live-mode
        "D"   #'md-mermaid-transient))

(use-package! md-mermaid
  :commands (md-mermaid-transient md-mermaid-render-current))

;;; markdown links: open + preview --------------------------------------------
;; gx / RET open the link at point; eldoc shows its URL in the echo area.
;; Pretty tables draw each row as one display string, so the cursor can't sit
;; on a single link there: on such a row every link in it is listed, and gx
;; asks which one to open.
(defun +tharun/md--link-entry (l)
  "(TEXT . URL) from a `markdown-link-at-pos' list L, or nil."
  (pcase-let ((`(,_beg ,_end ,text ,url ,ref) l))
    (when (and (not url) ref)           ; [text][ref] / [text][]
      (setq url (car (markdown-reference-definition
                      (if (string-empty-p ref) text ref)))))
    (when (and url (not (string-empty-p url)))
      (cons (if (and text (not (string-empty-p text))) text url) url))))

(defun +tharun/md--links-in (beg end)
  "Every link in BEG..END as (TEXT . URL), in order."
  (let (out)
    (save-excursion
      (goto-char beg)
      (while (re-search-forward
              "!?\\[\\|<[a-z]\\|\\b[a-z][a-z0-9.+-]*://\\|\\bmailto:" end t)
        (let* ((start (match-beginning 0))
               (l (markdown-link-at-pos (min (1+ start) end)))
               (e (+tharun/md--link-entry l)))
          (when (and e (nth 1 l) (> (nth 1 l) start))
            (push e out)
            (goto-char (min end (max (point) (nth 1 l))))))))
    (delete-dups (nreverse out))))

(defun +tharun/md-links-at-point ()
  "Links under point; on a pretty table row, all links in that row."
  (if-let* ((ov (cl-find-if (lambda (o) (overlay-get o 'markdown-table-wrap-pretty-display))
                            (overlays-at (point)))))
      (+tharun/md--links-in (overlay-start ov) (overlay-end ov))
    (when (markdown-link-p)
      (let ((l (markdown-link-at-pos (point))))
        (when (and (nth 0 l) (<= (nth 0 l) (point) (nth 1 l)))
          (when-let* ((e (+tharun/md--link-entry l))) (list e)))))))

(defun +tharun/md-open-link ()
  "Open the link at point. Several (table row) -> pick one."
  (interactive)
  (if-let* ((links (+tharun/md-links-at-point)))
      (let* ((cands (mapcar (lambda (e) (cons (format "%s  ->  %s" (car e) (cdr e)) (cdr e)))
                            links))
             (url (if (cdr cands)
                      (cdr (assoc (completing-read "Open link: " cands nil t) cands))
                    (cdar cands))))
        (markdown--browse-url url))  ; web -> browser, relative .md -> Emacs
    (call-interactively #'markdown-follow-thing-at-point))) ; wiki links etc.

(defun +tharun/md-ret ()
  "RET: open link if there is one, else evil-collection's `markdown-do'."
  (interactive)
  (if (+tharun/md-links-at-point)
      (+tharun/md-open-link)
    (call-interactively #'markdown-do)))

(defun +tharun/md-eldoc-links (&rest _)
  "Echo-area preview of the link(s) at point."
  (when-let* ((links (+tharun/md-links-at-point)))
    (mapconcat (lambda (e)
                 (concat (if (equal (car e) (cdr e)) ""
                           (concat (propertize (car e) 'face 'bold) "  "))
                         (propertize (cdr e) 'face 'link)))
               links "\n")))

(add-hook! 'markdown-mode-hook
  (defun +tharun/md-link-eldoc-h ()
    ;; depth -50: ahead of markdown-mode's own eldoc fn (hidden URLs only)
    (add-hook 'eldoc-documentation-functions #'+tharun/md-eldoc-links -50 t)
    (setq-local eldoc-echo-area-use-multiline-p t) ; one line per row link
    (eldoc-mode +1)))

;; eldoc only refreshes after whitelisted commands; evil motions aren't on it.
(after! eldoc
  (eldoc-add-command-completions "evil-" "markdown-" "+tharun/"))

;; gx is evil-exchange globally and evil-collection puts markdown-do on RET,
;; so bind after evil-collection's markdown setup (and once more on load in
;; case it never runs).
(defun +tharun/md-bind-link-keys (&rest _)
  (evil-define-key* '(normal motion) markdown-mode-map
    "gx" #'+tharun/md-open-link
    (kbd "RET") #'+tharun/md-ret
    [return] #'+tharun/md-ret))
(after! markdown-mode (+tharun/md-bind-link-keys))
(add-hook 'evil-collection-setup-hook
          (lambda (mode &rest _)
            (when (eq mode 'markdown-mode) (+tharun/md-bind-link-keys))))

;; set.lua: nu + relativenumber, colorcolumn=80, signcolumn, guicursor=""
(setq display-line-numbers-type 'relative)
(setq-default fill-column 80)
(add-hook 'prog-mode-hook #'display-fill-column-indicator-mode)
(setq evil-insert-state-cursor 'box      ; guicursor="" -> block everywhere
      evil-replace-state-cursor 'box)

;;; Editing options (set.lua) ------------------------------------------------
(setq-default tab-width 4
              standard-indent 4
              evil-shift-width 4
              indent-tabs-mode nil       ; expandtab
              truncate-lines t)          ; nowrap

(setq scroll-margin 8                    ; scrolloff=8
      evil-ex-search-highlight-all nil   ; nohlsearch
      evil-ex-search-case 'smart         ; ignorecase + smartcase
      require-final-newline nil)         ; fixendofline=false

;; formatoptions-=cro: no comment leader on o/O/RET
(setq +evil-want-o/O-to-continue-comments nil
      +default-want-RET-continue-comments nil)

;; autocmds.lua: strip ALL trailing whitespace on save (ws-butler only trims
;; lines you touched)
(add-hook 'before-save-hook #'delete-trailing-whitespace)

;; autocmds.lua: markdown gets soft wrap
(add-hook! 'markdown-mode-hook
  (setq-local truncate-lines nil)
  (visual-line-mode +1))

;; `s'/`S' are substitute in vim; evil-snipe hijacks them. Keep its nicer
;; f/t/;/, but give s/S back.
(remove-hook 'doom-first-input-hook #'evil-snipe-mode)

;;; Clipboard ---------------------------------------------------------------
;; nvim keeps the unnamed register separate from the system clipboard and uses
;; "+y explicitly. Emacs syncs every yank to the clipboard by default; undo that.
(setq select-enable-clipboard nil)

;;; Keymaps (remap.lua) -----------------------------------------------------
(defun +tharun/recenter-after (&rest _)
  "zz after a motion, but not when used as an operator target (d}, dn ...)."
  (unless (evil-operator-state-p) (recenter)))

(defun +tharun--goto-line (l) (goto-char (point-min)) (forward-line (1- l)))
(defun +tharun--last-line ()
  (let ((n (line-number-at-pos (point-max))))
    (if (and (> (buffer-size) 0) (eq (char-before (point-max)) ?\n)) (1- n) n)))

(defun +tharun/visual-move-lines (n)
  "Visual J/K (:m '>+1 / :m '<-2 then gv=gv): move selected lines by N."
  (let* ((vb evil-visual-beginning)
         (ve (if (and (> evil-visual-end vb)
                      (save-excursion (goto-char evil-visual-end) (bolp)))
                 (1- evil-visual-end) evil-visual-end))
         (l1 (line-number-at-pos vb))
         (l2 (line-number-at-pos ve))
         (other (if (> n 0) (1+ l2) (1- l1))))
    (when (<= 1 other (+tharun--last-line))
      (let (text)
        ;; cut the neighbour line
        (save-excursion
          (+tharun--goto-line other)
          (setq text (buffer-substring (line-beginning-position) (line-end-position)))
          (if (eq (char-after (line-end-position)) ?\n)
              (delete-region (line-beginning-position) (1+ (line-end-position)))
            (delete-region (1- (line-beginning-position)) (line-end-position))))
        ;; paste it on the other side of the block
        (save-excursion
          (if (> n 0)
              (progn (+tharun--goto-line l1) (insert text "\n"))
            (+tharun--goto-line l2)
            (if (and (eobp) (not (bolp)))
                (insert "\n" text)
              (insert text "\n"))))
        (let ((nl1 (+ l1 n)) (nl2 (+ l2 n)) beg end)
          (setq beg (progn (+tharun--goto-line nl1) (point))
                end (progn (+tharun--goto-line nl2) (line-end-position)))
          (indent-region beg end)
          (evil-visual-make-selection
           (progn (+tharun--goto-line nl1) (point))
           (progn (+tharun--goto-line nl2) (point))
           'line))))))
(defun +tharun/visual-move-down () (interactive) (+tharun/visual-move-lines 1))
(defun +tharun/visual-move-up   () (interactive) (+tharun/visual-move-lines -1))

;; n/N -> nzzzv, {/} -> {zz
(dolist (fn '(evil-ex-search-next evil-ex-search-previous
              evil-forward-paragraph evil-backward-paragraph))
  (advice-add fn :after #'+tharun/recenter-after))

(map!
 ;; j/k -> gj/gk
 :nv "j"     #'evil-next-visual-line
 :nv "k"     #'evil-previous-visual-line
 ;; <C-d>/<C-u> -> zz
 :n  "C-d"   (cmd! (evil-scroll-down 0) (recenter))
 :n  "C-u"   (cmd! (evil-scroll-up 0) (recenter))
 ;; J keeps cursor put (mzJ`z)
 :n  "J"     (cmd! (save-excursion (call-interactively #'evil-join)))
 ;; visual J/K move selection, reindent, reselect
 :v  "J"     #'+tharun/visual-move-down
 :v  "K"     #'+tharun/visual-move-up
 ;; netrw-ish
 :n  "-"     #'dired-jump
 ;; <C-s> save
 :nvi "C-s"  #'save-buffer
 ;; <C-S-v> paste system clipboard
 :ni "C-S-v" #'clipboard-yank
 ;; telescope git_files
 :n  "C-p"   #'projectile-find-file
 ;; quickfix: <C-t> cprev, <C-b> cnext (works on grep/compile/search buffers)
 :n  "C-t"   (cmd! (previous-error) (recenter))
 :n  "C-b"   (cmd! (next-error) (recenter))

 ;; LspAttach keymaps
 :n  "gr"    #'+lookup/references
 :n  "gR"    #'+lookup/references
 :n  "gi"    #'+lookup/implementations
 :nv "ga"    #'lsp-execute-code-action
 ;; your nvim has these reversed ([d = next); kept for muscle memory.
 ;; Doom's default for hunks ([d/]d) moves to [h/]h below.
 :n  "[d"    #'flycheck-next-error
 :n  "]d"    #'flycheck-previous-error
 :n  "]h"    #'+vc-gutter/next-hunk
 :n  "[h"    #'+vc-gutter/previous-hunk

 ;; minibuffer paste (clipboard is no longer the kill ring)
 (:map minibuffer-local-map "C-S-v" #'clipboard-yank)

 :leader
 ;; "+y / "+Y
 :desc "Yank to clipboard"      :nv "y" (cmd! (evil-use-register ?+) (call-interactively #'evil-yank))
 :desc "Yank line to clipboard" :n  "Y" (cmd! (evil-use-register ?+) (call-interactively #'evil-yank-line))
 :desc "Dired here (Ex)"        :n  "e" #'dired-jump
 ;; <leader>v* lsp group from nvim
 (:prefix ("v" . "lsp (nvim)")
  :desc "Diagnostic at point"   "d"  #'flycheck-display-error-at-point
  :desc "Rename"                "rn" #'lsp-rename
  :desc "References"            "rr" #'+lookup/references
  :desc "Restart LSP"           "rs" #'lsp-workspace-restart
  :desc "Code action"           "ca" #'lsp-execute-code-action
  :desc "Workspace symbols"     "ss" #'consult-lsp-symbols
  :desc "Toggle inlay hints"    "h"  #'lsp-inlay-hints-mode
  :desc "Start LSP"             "v"  #'lsp
  :desc "Stop LSP"              "k"  #'lsp-workspace-shutdown
  :desc "LSP info"              "i"  #'lsp-describe-session))

;; vim's p in visual mode overwrites the register (vim default). If you want
;; your <leader>p ("_dP) behavior on plain p instead, uncomment:
;; (setq evil-kill-on-visual-paste nil)

;;; LSP servers ---------------------------------------------------------------
;; Reuse the servers nvim's mason already installed.
(let ((mason (expand-file-name "~/.local/share/nvim/mason/bin")))
  (when (file-directory-p mason)
    (add-to-list 'exec-path mason)
    (setenv "PATH" (concat mason path-separator (getenv "PATH")))))

;;; Ex commands ---------------------------------------------------------------
(after! evil
  (evil-ex-define-cmd "Ex"  #'dired-jump)
  (evil-ex-define-cmd "Git" #'magit-status)
  (evil-ex-define-cmd "G"   #'magit-status)
  (evil-ex-define-cmd "mes" #'view-echo-area-messages))

(setq org-directory "~/org/")
