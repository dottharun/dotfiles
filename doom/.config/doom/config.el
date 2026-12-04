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

;; mermaid (flowchart, gantt, sequence, every Mermaid 12 type): pele.el runs
;; Obsidian's Pele renderer in a native module and shows SVG previews under
;; each ```mermaid fence. Overlays only, file untouched. Source folds to
;; "▸ Mermaid" except while the cursor is in it.
;; On a preview (j/k onto it):  + / - zoom in place   0 fit
;;   H J K L pan when zoomed     RET full size viewer (q back)
;; Ctrl+wheel over a preview zooms too.  Toggle: SPC m t d.  Export: SPC m D.
(defun +tharun/md-mermaid-maybe-h ()
  "Turn on mermaid previews only when the buffer has a mermaid fence."
  (when (save-excursion
          (goto-char (point-min))
          (re-search-forward "^[ \t]*\\(```+\\|~~~+\\)[ \t]*\\(mermaid\\|pele\\)" nil t))
    (pele-markdown-mode +1)
    ;; the mode may have been enabled while pele was still loading, before
    ;; `pele-markdown-mode-hook' had our wiring, so wire it here too
    (when pele-markdown-mode (+tharun/pele-wire-h))))
(add-hook 'markdown-mode-hook #'+tharun/md-mermaid-maybe-h)

(defun +tharun/pele-wire-h ()
  "Add the zoom step and the fold-cursor fix to the current buffer."
  (add-hook 'pele--inline-display-functions #'+tharun/pele-apply-zoom nil t)
  (add-hook 'post-command-hook #'+tharun/pele-unstick-h t t))
(add-hook 'pele-markdown-mode-hook #'+tharun/pele-wire-h)

(use-package! pele-markdown
  :commands pele-markdown-mode
  :init
  (setq pele-module-directory (expand-file-name "pele/modules/" doom-data-dir)
        pele-module-auto-install 'download   ; prebuilt module, first render
        pele-markdown-hide-source t
        pele-font-family "Iosevka Aile, Noto Sans, sans-serif"
        pele-font-family-mono "Iosevka Term, monospace")
  (map! :after markdown-mode
        :map markdown-mode-map
        :localleader
        "t d" #'pele-markdown-mode
        "D"   #'pele-export))

;; In view modes (SPC m v) the source never unfolds: only diagrams show, and
;; the "▸ Mermaid" label is hidden too. Editing modes keep reveal-at-cursor.
(defvar +tharun/pele-diagram-only-modes '(gfm-view-mode markdown-view-mode)
  "Major modes where mermaid fences show only the rendered diagram.")

(defadvice! +tharun/pele-diagram-only-a (fn preview)
  "Keep PREVIEW's source folded in `+tharun/pele-diagram-only-modes'."
  :around #'pele-markdown--display-source
  (if (not (apply #'derived-mode-p +tharun/pele-diagram-only-modes))
      (funcall fn preview)
    ;; pele unfolds when point, another window's point or the region is in
    ;; the block; judge from a spot just outside it with the others off.
    (let ((begin (marker-position (overlay-get preview 'pele-begin))))
      (cl-letf (((symbol-function 'region-active-p) #'ignore)
                ((symbol-function 'get-buffer-window-list) #'ignore))
        (save-excursion
          (goto-char (if (> begin (point-min)) (1- begin) (overlay-start preview)))
          (funcall fn preview))))
    (when-let* ((anchor (overlay-get preview 'pele-source-anchor)))
      (overlay-put anchor 'display ""))))

(defadvice! +tharun/pele-leave-up-a (fn direction)
  "Leaving a diagram upward in diagram-only modes: skip its hidden source.
pele steps onto the closing fence line; with the source folded that is
invisible, Emacs bounces point back below the image and k loops forever."
  :around #'pele--inline-leave
  (let ((preview pele--inline-focus))
    (funcall fn direction)
    (when (and (< direction 0) preview
               (apply #'derived-mode-p +tharun/pele-diagram-only-modes))
      (let ((begin (marker-position (overlay-get preview 'pele-begin))))
        (if (> begin (point-min))
            ;; end of the line above the fence
            (goto-char (1- begin))
          ;; nothing above the block: keep the keyboard on the diagram
          (pele--inline-focus preview))))))

(defvar-local +tharun/pele--prev-point nil
  "Point after the last command, to spot a motion that went nowhere.")

(defun +tharun/pele--folded-at (pos)
  "Preview whose folded source spans POS, in diagram-only modes."
  (seq-find (lambda (ov)
              (and (overlay-get ov 'pele-result)
                   (let ((src (overlay-get ov 'pele-source-overlay))
                         (begin (marker-position (overlay-get ov 'pele-begin))))
                     (and src (overlay-get src 'invisible)
                          (<= begin pos (overlay-start ov))))))
            pele--inline-overlays))

(defun +tharun/pele--step-above ()
  "Move to the line above the folded diagram at point, if point is in one."
  (when-let* ((ov (+tharun/pele--folded-at (point)))
              (begin (marker-position (overlay-get ov 'pele-begin))))
    (goto-char (if (> begin (point-min)) (1- begin) begin))
    t))

(defadvice! +tharun/pele-fold-step-a (fn direction &rest args)
  "Never land inside a folded diagram: step above the block instead.
Runs inside the motion command, before the command loop pushes point out of
invisible text. That push-out is what bounced point back under the diagram
and made `k' look stuck."
  :around #'pele--inline-move
  (prog1 (apply fn direction args)
    (when (and (< direction 0)
               (not pele--inline-focus)
               (apply #'derived-mode-p +tharun/pele-diagram-only-modes)
               (invisible-p (point)))
      (+tharun/pele--step-above))))

(defun +tharun/pele-unstick-h ()
  "Fallback for the same bounce, for motions pele does not advise."
  (prog1
      (when (and (apply #'derived-mode-p +tharun/pele-diagram-only-modes)
                 (not pele--inline-focus)
                 (integerp +tharun/pele--prev-point)
                 (= +tharun/pele--prev-point (point))  ; the motion went nowhere
                 (let ((motion (assq real-this-command pele--inline-motions)))
                   (and motion (< (cadr motion) 0))))
        (+tharun/pele--step-above))
    (setq +tharun/pele--prev-point (point))))

;; In view modes a diagram is one giant screen line, so the visual-line motions
;; (k / j here, since visual-line-mode is on) step inside that line and point
;; never moves: the cursor looks stuck beside the preview. Move by buffer
;; lines instead; pele's own handler still takes the cursor onto and off the
;; images.
(defun +tharun/pele-logical-line-motion (fn &rest _)
  "Call FN in editing modes; step by buffer lines in diagram-only modes."
  (if (not (apply #'derived-mode-p +tharun/pele-diagram-only-modes))
      (apply fn nil)
    (call-interactively (if (eq this-command 'evil-next-visual-line)
                            'evil-next-line
                          'evil-previous-line))))

(with-eval-after-load 'evil
  (dolist (cmd '(evil-previous-visual-line evil-next-visual-line))
    (advice-add cmd :around #'+tharun/pele-logical-line-motion)))

;; Inline zoom: SVG re-rasterises at any size, so the zoomed image stays sharp.
;; It is cropped (display slice) to the fitted size, so the layout never moves.
(defun +tharun/pele--fit-size (ov)
  "Pixel (W . H) of OV's preview as fitted to the window."
  (let* ((res (overlay-get ov 'pele-result))
         (w (image-property (overlay-get ov 'pele-image) :width)))
    (cons w (round (* w (/ (float (plist-get res :height)) (plist-get res :width)))))))

(defun +tharun/pele--zoomed-image (ov width)
  "OV's diagram rendered WIDTH pixels wide, cached per result and width."
  (let ((res (overlay-get ov 'pele-result))
        (c (overlay-get ov '+tharun-zoom-image)))
    (if (and c (eq (nth 0 c) res) (= (nth 1 c) width))
        (nth 2 c)
      (let ((img (create-image (plist-get res :svg) 'svg t :width width :scale 1.0)))
        (overlay-put ov '+tharun-zoom-image (list res width img))
        img))))

(defun +tharun/pele-apply-zoom (ov)
  "Redraw OV's preview at its zoom level and pan offset."
  (when-let* ((s (overlay-get ov 'after-string))
              (i (text-property-any 0 (length s) 'pele-overlay ov s))
              (base (overlay-get ov 'pele-image)))
    (let ((z (or (overlay-get ov '+tharun-zoom) 1.0))
          (s (copy-sequence s)))
      (put-text-property
       i (1+ i) 'display
       (if (<= z 1.0)
           base
         (pcase-let ((`(,w . ,h) (+tharun/pele--fit-size ov))
                     (`(,x . ,y) (or (overlay-get ov '+tharun-pan) '(0 . 0))))
           (list (list 'slice x y w h)
                 (+tharun/pele--zoomed-image ov (floor (* w z))))))
       s)
      (overlay-put ov 'after-string s))))

(defun +tharun/pele--target (&optional event)
  "Preview under mouse EVENT, else the one the keyboard is on."
  (or (when-let* ((pos (and event (event-start event)))
                  (str (posn-string pos)))
        (get-text-property (cdr str) 'pele-overlay (car str)))
      ;; the focus keymap exits before our command runs, which moves the
      ;; focused preview into `pele--inline-below'
      pele--inline-focus
      pele--inline-below))

(defun +tharun/pele--view (ov zoom x y)
  "Set OV to ZOOM (1..8) with pan X Y clamped, then redraw."
  (pcase-let* ((`(,w . ,h) (+tharun/pele--fit-size ov))
               (z (min 8.0 (max 1.0 zoom))))
    (overlay-put ov '+tharun-zoom z)
    (overlay-put ov '+tharun-pan
                 (cons (max 0 (min (- (floor (* w z)) w) (round x)))
                       (max 0 (min (- (floor (* h z)) h) (round y)))))
    (+tharun/pele-apply-zoom ov)))

(defun +tharun/pele--done (ov event)
  "Keep the keyboard on OV after a key command (mouse leaves point alone)."
  (unless event (pele--inline-focus ov)))

(defun +tharun/pele-zoom (factor &optional event)
  "Zoom the preview by FACTOR around its visible centre."
  (when-let* ((ov (+tharun/pele--target event))
              ((overlay-get ov 'pele-result)))
    (pcase-let* ((`(,w . ,h) (+tharun/pele--fit-size ov))
                 (z (or (overlay-get ov '+tharun-zoom) 1.0))
                 (nz (min 8.0 (max 1.0 (* z factor))))
                 (r (/ nz z))
                 (`(,x . ,y) (or (overlay-get ov '+tharun-pan) '(0 . 0))))
      (+tharun/pele--view ov nz
                          (- (* (+ x (/ w 2.0)) r) (/ w 2.0))
                          (- (* (+ y (/ h 2.0)) r) (/ h 2.0))))
    (+tharun/pele--done ov event)))

(defun +tharun/pele-zoom-in (&optional event)
  (interactive (list (when (mouse-event-p last-input-event) last-input-event)))
  (+tharun/pele-zoom 1.25 event))
(defun +tharun/pele-zoom-out (&optional event)
  (interactive (list (when (mouse-event-p last-input-event) last-input-event)))
  (+tharun/pele-zoom 0.8 event))
(defun +tharun/pele-zoom-fit ()
  (interactive)
  (when-let* ((ov (+tharun/pele--target)))
    (+tharun/pele--view ov 1.0 0 0)
    (+tharun/pele--done ov nil)))

(defun +tharun/pele-pan (dx dy)
  "Pan the zoomed preview by DX DY tenths of its visible size."
  (when-let* ((ov (+tharun/pele--target))
              ((overlay-get ov 'pele-result)))
    (pcase-let ((`(,w . ,h) (+tharun/pele--fit-size ov))
                (`(,x . ,y) (or (overlay-get ov '+tharun-pan) '(0 . 0))))
      (+tharun/pele--view ov (or (overlay-get ov '+tharun-zoom) 1.0)
                          (+ x (* dx w 0.1)) (+ y (* dy h 0.1))))
    (+tharun/pele--done ov nil)))

(after! pele
  ;; keys while the cursor is on a preview (pele's focus keymap)
  (define-key pele--inline-focus-map "+" #'+tharun/pele-zoom-in)
  (define-key pele--inline-focus-map "=" #'+tharun/pele-zoom-in)
  (define-key pele--inline-focus-map "-" #'+tharun/pele-zoom-out)
  (define-key pele--inline-focus-map "0" #'+tharun/pele-zoom-fit)
  (define-key pele--inline-focus-map "H" (cmd! (+tharun/pele-pan -1 0)))
  (define-key pele--inline-focus-map "L" (cmd! (+tharun/pele-pan 1 0)))
  (define-key pele--inline-focus-map "K" (cmd! (+tharun/pele-pan 0 -1)))
  (define-key pele--inline-focus-map "J" (cmd! (+tharun/pele-pan 0 1)))
  ;; mouse over a preview
  (dolist (k '([C-wheel-up] [C-mouse-4]))
    (define-key pele--inline-image-map k #'+tharun/pele-zoom-in))
  (dolist (k '([C-wheel-down] [C-mouse-5]))
    (define-key pele--inline-image-map k #'+tharun/pele-zoom-out)))

;; SPC m v: flip between reading (gfm-view-mode, read-only, markup hidden) and
;; whatever mode the file was being edited in. Point stays put.
(defvar-local +tharun--md-edit-mode nil "Mode to return to from the view mode.")
(put '+tharun--md-edit-mode 'permanent-local t) ; survive the mode switch

(defun +tharun/md-toggle-view ()
  "Toggle `gfm-view-mode' on and off, keeping mermaid previews alive."
  (interactive)
  ;; changing major mode tears pele's previews down, so restart it after
  (let ((pele (bound-and-true-p pele-markdown-mode)))
    (if (derived-mode-p 'gfm-view-mode 'markdown-view-mode)
        (funcall (or +tharun--md-edit-mode #'gfm-mode))
      (setq +tharun--md-edit-mode major-mode)
      (gfm-view-mode))
    (when pele (pele-markdown-mode 1))))

;; view modes' keymaps inherit markdown-mode-map, so this covers them too
(map! :after markdown-mode
      :map markdown-mode-map
      :localleader
      :desc "Toggle GFM view" "v" #'+tharun/md-toggle-view)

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

(setq evil-ex-search-highlight-all nil   ; nohlsearch
      evil-ex-search-case 'smart         ; ignorecase + smartcase
      require-final-newline nil)         ; fixendofline=false

;; scrolloff=8, but only in file buffers. A margin in terminals, dired,
;; magit etc. keeps point off the bottom rows, which drags a shell prompt up
;; toward the middle. Mode changes wipe locals, hence this hook.
(setq-default scroll-margin 0)
(add-hook! 'after-change-major-mode-hook
  (defun +tharun/file-scrolloff-h ()
    (when buffer-file-name (setq-local scroll-margin 8))))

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
  (when (and buffer-file-name (not (evil-operator-state-p))) (recenter)))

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
 :n  "C-d"   (cmd! (evil-scroll-down 0) (when buffer-file-name (recenter)))
 :n  "C-u"   (cmd! (evil-scroll-up 0) (when buffer-file-name (recenter)))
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
 ;; telescope git_files / fff find_files, with live preview (see Pickers)
 :n  "C-p"   #'+tharun/find-file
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

;;; Pickers (fff.nvim-ish) ----------------------------------------------------
;; Lists:   SPC ,  workspace buffers    SPC <  all buffers    SPC b b  same as ,
;;          C-p    project files        SPC f r  recent files  SPC s b  lines
;;          SPC /  grep project         SPC s d  grep cwd
;; Inside any picker:
;;   C-n/C-p (or C-j/C-k) move   RET open    C-v open in right split
;;   C-s open in split below     C-d/C-u scroll the preview
;;   C-SPC preview (grep/recent) M-m mark    C-q export marked/all (quickfix-ish)
;;   C-; act on candidate (embark)
;; Buffer lists preview as you move. Space-separated words match in any order
;; (orderless); prefix a word with ~ for typo-tolerant flex matching.

(defun +tharun/find-file ()
  "Project files, recently opened first, previewed as you move (fff-style)."
  (interactive)
  (require 'consult)
  (let ((root (doom-project-root)))
    (if (not root)
        (call-interactively #'find-file) ; no project: plain find-file
      (let* ((default-directory root)
             (files (projectile-project-files root))
             (known (make-hash-table :test #'equal :size (length files)))
             (current (and buffer-file-name
                           (file-relative-name buffer-file-name root)))
             (preview (consult--file-preview))
             recent rest)
        (dolist (f files) (puthash f t known))
        ;; recency first (fff ranks by frecency), current file last
        (dolist (f (bound-and-true-p recentf-list))
          (let ((rel (file-relative-name f root)))
            (when (and (eq (gethash rel known) t) (not (equal rel current)))
              (puthash rel 'seen known)
              (push rel recent))))
        (dolist (f files)
          (when (and (eq (gethash f known) t) (not (equal f current)))
            (push f rest)))
        (find-file
         (expand-file-name
          (consult--read (nconc (nreverse recent)
                                (sort rest #'string<)
                                (and current (gethash current known) (list current)))
                         :prompt (format "Find file [%s]: " (abbreviate-file-name root))
                         :category 'file
                         :sort nil
                         :require-match t
                         :history 'file-name-history
                         :preview-key '(:debounce 0.1 any)
                         :state (lambda (action cand)
                                  (funcall preview action
                                           (and cand (expand-file-name cand root)))))
          root))))))

;; C-v / C-s: let the picker open its target as usual, then move it into a
;; split and put the original buffer back.
(defvar +tharun--pick-origin nil "(WINDOW BUFFER POINT START) when a picker opened.")
(add-hook! 'minibuffer-setup-hook
  (defun +tharun/remember-pick-origin-h ()
    (when (= (minibuffer-depth) 1)
      (let ((w (minibuffer-selected-window)))
        (setq +tharun--pick-origin
              (and (window-live-p w)
                   (list w (window-buffer w) (window-point w) (window-start w))))))))

(defconst +tharun--splittable-categories
  '(file project-file buffer multi-category consult-grep consult-location
    consult-xref xref-location imenu bookmark consult-flycheck-error)
  "Picker categories whose result is \"open something in this window\".")

(defun +tharun/pick-in-split (side fallback)
  "Exit the picker, opening the choice in a new SIDE split. Else FALLBACK."
  (if (not (memq (vertico--metadata-get 'category) +tharun--splittable-categories))
      (call-interactively fallback)
    (let ((origin +tharun--pick-origin))
      (run-at-time
       0 nil
       (lambda ()
         (pcase-let ((`(,w ,a ,pt ,start) origin))
           (when (window-live-p w)
             (let ((b (window-buffer w))
                   (bpt (window-point w))
                   (new (split-window w nil side)))
               (set-window-buffer new b)
               (set-window-point new bpt)
               (when (buffer-live-p a)
                 (set-window-buffer w a)
                 (set-window-start w start t)
                 (set-window-point w pt))
               (select-window new)))))))
    (vertico-exit)))

(defun +tharun/pick-preview-scroll (dir)
  "Scroll the window the picker previews into, half a page in DIR."
  (let ((w (minibuffer-selected-window)))
    (when (window-live-p w)
      (with-selected-window w
        (let ((n (max 1 (/ (window-body-height) 2))))
          (ignore-errors (if (> dir 0) (scroll-up n) (scroll-down n))))))))

(after! vertico
  (map! :map vertico-map
        "C-n" #'vertico-next
        "C-p" #'vertico-previous
        "C-v" (cmd! (+tharun/pick-in-split 'right #'vertico-scroll-up))
        "C-s" (cmd! (+tharun/pick-in-split 'below #'ignore))
        "C-d" (cmd! (+tharun/pick-preview-scroll 1))
        "C-u" (cmd! (+tharun/pick-preview-scroll -1))
        "M-m" #'embark-select
        "C-q" #'embark-export))

;;; Terminal (ghostel = libghostty in Emacs) ----------------------------------
;; SPC o t  toggle popup terminal (1/3)   SPC o T  terminal in this window
;; Splits:  C-w v / C-w s (V/S follow)    resize C-w + - < >, =, N C-w | _
;; Zoom: SPC w m m (again to restore), C-w o enlarge, SPC w u undo layout.
;; Esc first if the terminal is in insert state, else SPC/C-w go to the shell.
;; Mouse: drag any split border; 3px dividers so they're easy to grab.
;; read while ghostel loads, so set it before rather than in `after!'
(setq ghostel-module-auto-install 'download) ; prebuilt libghostty module

(setq window-divider-default-right-width 3
      window-divider-default-bottom-width 3)

;; Doom's term popup rule, but 1/3 high (2:1 with the code above)
(set-popup-rule! "^\\*doom:\\(?:v?term\\|e?shell\\|ghostel\\)-popup"
  :vslot -5 :size 0.33 :select t :modeline nil :quit nil :ttl nil)
