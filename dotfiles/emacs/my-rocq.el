;;; my-rocq.el --- Proof General and UniMath's Dune build -*- lexical-binding: t; -*-

(require 'seq)

(declare-function company-coq-mode "company-coq" (&optional arg))
(declare-function compile "compile" (command &optional comint))
(declare-function package-installed-p "package" (package &optional min-version))
(declare-function package-install "package" (pkg &optional dont-select))
(declare-function package-refresh-contents "package" (&optional async))

(defvar coq-compile-before-require)
(defvar coq-load-path)
(defvar coq-prog-args)
(defvar coq-prog-name)
(defvar coq-use-project-file)
(defvar proof-script-buffer)

(defvar-local my/unimath--root nil
  "Root of the Dune-based UniMath checkout for this source buffer.")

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

(defun my/unimath--source-root (file)
  "Return the absolute Dune-based UniMath checkout root for FILE, or nil."
  (when (and file (not (file-remote-p file)) (string-suffix-p ".v" file))
    (let ((root (locate-dominating-file file "dune-project")))
      (when (and root
                 (file-exists-p (expand-file-name "coq-unimath.opam" root))
                 (file-exists-p (expand-file-name "UniMath/dune" root))
                 (file-in-directory-p file (expand-file-name "UniMath/" root)))
        ;; Dune receives this as a process argument, with no shell to expand ~.
        (file-name-as-directory (expand-file-name root))))))

(defun my/unimath--switch-bin (root)
  "Return ROOT's local opam bin directory, if the switch exists."
  (when (file-directory-p (expand-file-name "_opam" root))
    (expand-file-name "_opam/bin/" root)))

(defun my/unimath--configure-proof-general ()
  "Keep Proof General's UniMath options separate from the legacy build."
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
          (user-error "UniMath has a local switch, but Emacs cannot find opam"))
        (unless (and (file-executable-p dune)
                     (file-executable-p (expand-file-name "rocq" bin)))
          (user-error "Install Dune and Rocq in UniMath's local opam switch"))
        (list opam "exec" "--switch" (directory-file-name root) "--" dune))
    (unless (executable-find "rocq")
      (user-error "Emacs cannot find Rocq; set up UniMath's local opam switch"))
    (list (or (executable-find "dune")
              (user-error "Emacs cannot find Dune; set up UniMath's local opam switch")))))

(defun my/unimath--start-toplevel (start name program &optional startfile &rest args)
  "Start the UniMath proof process through Dune; otherwise delegate to START."
  (if (and my/unimath--root (equal name "coq"))
      (progn
        (unless (file-exists-p buffer-file-name)
          (user-error "Save this file before starting the UniMath proof process"))
        (let* ((default-directory my/unimath--root)
               (file (file-relative-name buffer-file-name default-directory))
               (command (my/unimath--dune-command default-directory)))
          (message "UniMath: dune rocq top %s" file)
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
  "Save and build the current UniMath file and its dependencies with Dune."
  (interactive)
  (unless my/unimath--root
    (user-error "This is not a source buffer in a Dune-based UniMath checkout"))
  (let* ((default-directory my/unimath--root)
         (target (concat (file-name-sans-extension
                          (file-relative-name buffer-file-name default-directory))
                         ".vo"))
         (command (append (my/unimath--dune-command default-directory)
                          (list "build" "--display=short" target))))
    (save-buffer)
    (compile (mapconcat #'shell-quote-argument command " "))))

(defvar-keymap my/unimath--keys
  "C-c m" #'my/unimath-build-file)

(defun my/rocq-setup-buffer ()
  "Enable Rocq editing conveniences and detect UniMath source buffers."
  (setq-local default-input-method "TeX")
  (when-let* ((root (my/unimath--source-root buffer-file-name)))
    (setq-local my/unimath--root root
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
