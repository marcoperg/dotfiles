;;; my-rocq.el --- Proof General for UniMath and the SymplPadic workspace -*- lexical-binding: t; -*-

(require 'seq)

(declare-function company-coq-mode "company-coq" (&optional arg))
(declare-function compile "compile" (command &optional comint))
(declare-function package-installed-p "package" (package &optional min-version))
(declare-function package-install "package" (pkg &optional dont-select))
(declare-function package-refresh-contents "package" (&optional async))

(defvar company-coq-live-on-the-edge)
(defvar coq-compile-before-require)
(defvar coq-load-path)
(defvar coq-prog-args)
(defvar coq-prog-name)
(defvar coq-use-project-file)
(defvar proof-script-buffer)

(defvar-local my/unimath--root nil
  "Dune build root for this source buffer: the workspace or standalone UniMath.")

(defvar my/rocq-script-width-fraction (/ 2.0 3)
  "Fraction of the two-column Rocq layout reserved for the script.")

(defun my/rocq--layout-windows (layout script goals response &optional policy)
  "Stack GOALS above RESPONSE beside a wider Rocq SCRIPT."
  ;; PG's smart policy always picks three columns with our zero split-width
  ;; threshold.  Startup runs in the shell buffer, so check the script itself.
  (if (and (memq policy '(smart hybrid))
           (with-current-buffer (or script (window-buffer)) (derived-mode-p 'coq-mode)))
      (prog1 (funcall layout script goals response 'hybrid)
        ;; PG leaves the script selected after splitting the columns equally.
        (let ((width (round (* my/rocq-script-width-fraction
                               (window-total-width (window-main-window))))))
          (adjust-window-trailing-edge nil (- width (window-total-width)) t)))
    (funcall layout script goals response policy)))

(with-eval-after-load 'pg-response
  (unless (advice-member-p #'my/rocq--layout-windows 'proof-select-three-b)
    (advice-add 'proof-select-three-b :around #'my/rocq--layout-windows)))

(defun my/rocq-install-emacs-packages ()
  "Install Proof General and Company-Coq without saving selections in init.el."
  (interactive)
  (require 'package)
  (let ((missing (seq-remove #'package-installed-p '(proof-general company-coq))))
    (when missing
      (package-refresh-contents)
      (dolist (package missing)
        (package-install package t))))
  (message "Rocq editing is ready. Open a .v file (or use M-x coq-mode)."))

(defun my/rocq--guard-easycrypt-backtracking (record-state)
  "Keep EasyCrypt's RECORD-STATE hook from writing to a Rocq script."
  ;; Proof General may run this hook in the shell or in the script buffer.
  (unless (and (buffer-live-p (bound-and-true-p proof-script-buffer))
               (with-current-buffer proof-script-buffer
                 (derived-mode-p 'coq-mode)))
    (funcall record-state)))

(with-eval-after-load 'easycrypt-hooks
  ;; This global hook can fill Rocq's undo spans with state 0 before the
  ;; Rocq hook runs, leading to BackTo 0 and the "edit_at dummy" anomaly.
  (when (and (fboundp 'easycrypt-set-state-infos)
             (not (advice-member-p #'my/rocq--guard-easycrypt-backtracking
                                   'easycrypt-set-state-infos)))
    (advice-add 'easycrypt-set-state-infos :around
                #'my/rocq--guard-easycrypt-backtracking)))

(defun my/rocq--sympl-workspace-p (root)
  "Whether the Dune workspace at ROOT contains UniMath and SymplPadic sources."
  (and root
       (file-regular-p (expand-file-name "UniMath/coq-unimath.opam" root))
       (file-regular-p (expand-file-name "sympl-padic-rocq/sympl-padic-rocq/general.v" root))))

(defun my/unimath--source-root (file)
  "Return the absolute Dune root for a managed Rocq source FILE, or nil.
In the shared workspace, both theories use its root and opam switch.
A standalone UniMath checkout continues to use its own Dune project."
  (when (and file (not (file-remote-p file)) (string-suffix-p ".v" file)
             ;; Build trees can contain copies of the project markers and sources.
             (not (string-match-p "/\\(?:_build\\|_opam\\)/" (expand-file-name file))))
    (let ((workspace (locate-dominating-file file "dune-workspace"))
          (project (locate-dominating-file file "dune-project")))
      (cond
       ((my/rocq--sympl-workspace-p workspace)
        (when (seq-some (lambda (dir)
                          (file-in-directory-p file (expand-file-name dir workspace)))
                        '("UniMath/UniMath/" "sympl-padic-rocq/sympl-padic-rocq/"))
          (file-name-as-directory (expand-file-name workspace))))
       ((and project
             (file-regular-p (expand-file-name "coq-unimath.opam" project))
             (file-regular-p (expand-file-name "UniMath/dune" project))
             (file-in-directory-p file (expand-file-name "UniMath/" project)))
        (file-name-as-directory (expand-file-name project)))))))

(defun my/unimath--switch-bin (root)
  "Return ROOT's local opam bin directory, if the switch exists."
  (when (file-directory-p (expand-file-name "_opam" root))
    (expand-file-name "_opam/bin/" root)))

(defun my/unimath--configure-proof-general ()
  "Use the managed build root's Rocq and let Dune supply the proof options."
  ;; The upstream _CoqProject targets in-tree objects and uses -type-in-type.
  ;; Dune supplies the flags and load path; PG should not build Requires itself.
  (let ((bin (my/unimath--switch-bin my/unimath--root)))
    (setq-local coq-use-project-file nil
                coq-compile-before-require nil
                coq-prog-args nil
                coq-load-path nil
                coq-prog-name (if bin (expand-file-name "rocq" bin) "rocq"))))

(defun my/unimath--dune-command (root)
  "Return the Dune command prefix for ROOT, preferring its local opam switch."
  (if-let* ((bin (my/unimath--switch-bin root)))
      (let ((dune (expand-file-name "dune" bin))
            (opam (executable-find "opam")))
        (unless opam
          (user-error "The Rocq build has a local switch, but Emacs cannot find opam"))
        (unless (and (file-executable-p dune)
                     (file-executable-p (expand-file-name "rocq" bin)))
          (user-error "Install Dune and Rocq in the build root's opam switch"))
        (list opam "exec" "--switch" (directory-file-name root) "--" dune))
    (unless (executable-find "rocq")
      (user-error "Emacs cannot find Rocq; set up the build root's opam switch"))
    (list (or (executable-find "dune")
              (user-error "Emacs cannot find Dune; set up the build root's opam switch")))))

(defun my/unimath--start-toplevel (start name program &optional startfile &rest args)
  "Start the managed proof process through Dune; otherwise delegate to START."
  (if (and my/unimath--root (equal name "coq"))
      (progn
        (unless (file-exists-p buffer-file-name)
          (user-error "Save this file before starting the Dune proof process"))
        (let* ((default-directory my/unimath--root)
               (file (file-relative-name buffer-file-name default-directory))
               (command (my/unimath--dune-command default-directory)))
          (message "Rocq: dune rocq top %s" file)
          (apply start name (car command) startfile
                 (append (cdr command)
                         (list "rocq" "top" "--root" default-directory
                               file "--" "-emacs")))))
    (apply start name program startfile args)))

;; Override only the inferior process launch: PG still detects the version
;; and capabilities of the real Rocq binary instead of probing Dune.
(with-eval-after-load 'scomint
  (unless (advice-member-p #'my/unimath--start-toplevel 'scomint-make)
    (advice-add 'scomint-make :around #'my/unimath--start-toplevel)))

(defun my/unimath-build-file ()
  "Save and build the current managed Rocq file and its dependencies with Dune."
  (interactive)
  (unless my/unimath--root
    (user-error "This is not a managed UniMath or SymplPadic source buffer"))
  (let* ((default-directory my/unimath--root)
         (target (concat (file-name-sans-extension
                          (file-relative-name buffer-file-name default-directory))
                         ".vo"))
         (command (append (my/unimath--dune-command default-directory)
                          (list "build" "--root" default-directory "--display=short" target))))
    (save-buffer)
    (compile (mapconcat #'shell-quote-argument command " "))))

(defvar-keymap my/unimath--keys
  "C-c m" #'my/unimath-build-file)

(defun my/rocq-setup-buffer ()
  "Enable Rocq editing conveniences and detect managed Dune source buffers."
  (setq-local default-input-method "TeX")
  (when-let* ((root (my/unimath--source-root buffer-file-name)))
    (setq-local my/unimath--root root
                ;; Imported lemma names are an opt-in Company-Coq backend.
                company-coq-live-on-the-edge t
                fill-column 100)
    (use-local-map (make-composed-keymap my/unimath--keys (current-local-map)))
    (my/unimath--configure-proof-general)
    ;; Run after directory/file variables but before PG reads _CoqProject.
    (add-hook 'hack-local-variables-hook #'my/unimath--configure-proof-general -50 t)
    ;; Pick up a switch even if it was created after the buffer was opened.
    (add-hook 'proof-shell-before-process-hook
              #'my/unimath--configure-proof-general -50 t))
  (when (fboundp 'company-coq-mode)
    (company-coq-mode 1)))

(provide 'my-rocq)
;;; my-rocq.el ends here
