;;; test_rocq.el --- Isolated tests for the Rocq setup -*- lexical-binding: t; -*-

(require 'cl-lib)
(require 'compile)
(require 'ert)
(require 'package)

(defconst my/test-rocq-directory (file-name-directory load-file-name))
(load (expand-file-name "../dotfiles/emacs/my-rocq.el" my/test-rocq-directory)
      nil t)

(defvar coq-compile-before-require)
(defvar coq-load-path)
(defvar coq-mode-hook)
(defvar coq-prog-args)
(defvar coq-prog-name)
(defvar coq-use-project-file)
(defvar proof-script-buffer)

(cl-defmacro my/test-with-unimath ((root file) &rest body)
  "Create a mock checkout and bind ROOT and FILE around BODY."
  (declare (indent 1))
  `(let* ((,root (file-name-as-directory (make-temp-file "UniMath checkout " t)))
          (,file (expand-file-name "UniMath/Foundations/PartB.v" ,root)))
     (unwind-protect
         (progn
           (make-directory (file-name-directory ,file) t)
           (dolist (path '("dune-project" "coq-unimath.opam" "UniMath/dune"
                           "UniMath/Foundations/PartB.v"))
             (write-region "" nil (expand-file-name path ,root) nil 'silent))
           ,@body)
       (delete-directory ,root t))))

(ert-deftest my/rocq-registration-does-not-load-or-install-packages ()
  (let ((load-file-name
         (expand-file-name "../dotfiles/emacs/init.el" my/test-rocq-directory))
        (coq-mode-hook nil))
    (cl-letf (((symbol-function 'my/rocq-install-emacs-packages) nil)
              ((symbol-function 'my/rocq-setup-buffer) nil))
      (with-temp-buffer
        (insert-file-contents load-file-name)
        (search-forward "; Rocq / UniMath")
        (beginning-of-line)
        (let ((start (point)))
          (search-forward "; Load/check this optional installation")
          (beginning-of-line)
          (cl-letf (((symbol-function 'load)
                     (lambda (&rest _) (ert-fail "Unexpected load at startup")))
                    ((symbol-function 'package-install)
                     (lambda (&rest _) (ert-fail "Unexpected installation")))
                    ((symbol-function 'package-refresh-contents)
                     (lambda (&rest _) (ert-fail "Unexpected archive refresh"))))
            (eval-region start (point)))))
      (should (autoloadp (symbol-function 'my/rocq-install-emacs-packages)))
      (should (autoloadp (symbol-function 'my/rocq-setup-buffer)))
      (should (memq 'my/rocq-setup-buffer coq-mode-hook)))))

(ert-deftest my/rocq-installation-is-explicit-and-keeps-init-clean ()
  (let (calls)
    (cl-letf (((symbol-function 'package-refresh-contents)
               (lambda () (push 'refresh calls)))
              ((symbol-function 'package-installed-p) #'ignore)
              ((symbol-function 'package-install)
               (lambda (&rest args) (push args calls))))
      (my/rocq-install-emacs-packages))
      (should (equal (nreverse calls)
                   '(refresh (proof-general t) (company-coq t))))))

(ert-deftest my/rocq-easycrypt-hook-does-not-write-rocq-undo-states ()
  (let ((proof-script-buffer nil)
        (record-state (lambda () 0)))
    (with-temp-buffer
      (let ((proof-script-buffer (current-buffer)))
        (setq major-mode 'coq-mode)
        (should-not (my/rocq--guard-easycrypt-backtracking record-state))
        (with-temp-buffer
          (setq major-mode 'coq-shell-mode)
          (should-not (my/rocq--guard-easycrypt-backtracking record-state)))
        (setq major-mode 'easycrypt-mode)
        (should (eq (my/rocq--guard-easycrypt-backtracking record-state) 0))))
    (should (eq (my/rocq--guard-easycrypt-backtracking record-state) 0))))

(ert-deftest my/rocq-only-opts-in-unimath-source-files ()
  (my/test-with-unimath (root file)
    (should (equal (my/unimath--source-root file) root))
    (should-not (my/unimath--source-root (expand-file-name "Scratch.v" root)))
    (should-not (my/unimath--source-root
                 (expand-file-name "_build/default/UniMath/Foundations/PartB.v" root)))
    (should-not (my/unimath--source-root
                 (expand-file-name "UniMath/README.md" root)))
    (should-not (my/unimath--source-root "/ssh:host:/UniMath/UniMath/PartB.v"))
    (delete-file (expand-file-name "coq-unimath.opam" root))
    (should-not (my/unimath--source-root file))))

(ert-deftest my/rocq-sibling-theories-share-one-dune-root ()
  (let* ((root (file-name-as-directory (make-temp-file "SymplPadic workspace " t)))
         (files '("UniMath/UniMath/Foundations/PartB.v"
                  "sympl-padic-rocq/sympl-padic-rocq/general.v"
                  "sympl-padic-rocq/sympl-padic-rocq/nonsqueezing.v")))
    (unwind-protect
        (progn
          (dolist (path (append '("dune-workspace" "dune-project" "dune"
                                  "UniMath/dune-project" "UniMath/coq-unimath.opam"
                                  "UniMath/UniMath/dune" "sympl-padic-rocq/_CoqProject")
                                files))
            (let ((absolute (expand-file-name path root)))
              (make-directory (file-name-directory absolute) t)
              (write-region "" nil absolute nil 'silent)))
          (make-directory (expand-file-name "_opam/bin" root) t)
          (dolist (path files)
            (with-temp-buffer
              (setq buffer-file-name (expand-file-name path root))
              (my/rocq-setup-buffer)
              (should (equal my/unimath--root root))
              (should (eq (key-binding (kbd "C-c m")) #'my/unimath-build-file))
              (should (equal coq-prog-name (expand-file-name "_opam/bin/rocq" root)))
              (should-not coq-use-project-file)
              (should (bound-and-true-p company-coq-live-on-the-edge))
              (cl-letf (((symbol-function 'my/unimath--dune-command)
                         (lambda (dir) (should (equal dir root)) '("dune"))))
                (should (equal (my/unimath--start-toplevel #'list "coq" "rocq")
                               (list "coq" "dune" nil "rocq" "top" "--root"
                                     root path "--" "-emacs"))))))
          (dolist (path '("_build/default/UniMath/UniMath/Foundations/PartB.v"
                          "sympl-padic-rocq/Scratch.v" "other-project/test.v"))
            (should-not (my/unimath--source-root (expand-file-name path root)))))
      (delete-directory root t))))

(ert-deftest my/rocq-unimath-expands-an-abbreviated-checkout-root ()
  (my/test-with-unimath (root file)
    (let ((process-environment (copy-sequence process-environment)))
      (setenv "HOME" (directory-file-name root))
      ;; `locate-dominating-file' can abbreviate a path under HOME.
      (cl-letf (((symbol-function 'locate-dominating-file)
                 (lambda (_file _marker) "~/")))
        (should (equal (my/unimath--source-root file) root))))))

(ert-deftest my/rocq-unimath-buffer-keeps-legacy-flags-out ()
  (my/test-with-unimath (root file)
    (let ((coq-use-project-file t)
          (coq-compile-before-require t))
      (make-directory (expand-file-name "_opam/bin" root) t)
      (with-temp-buffer
        (setq buffer-file-name file)
        (my/rocq-setup-buffer)
        (should (= fill-column 100))
        (should (eq (key-binding (kbd "C-c m")) #'my/unimath-build-file))
        (should (equal default-input-method "TeX"))
        (should-not coq-use-project-file)
        ;; Simulate locals being applied before Proof General's reader runs.
        (setq-local coq-use-project-file t
                    coq-compile-before-require t
                    coq-prog-args '("-type-in-type")
                    coq-load-path '(("UniMath" "UniMath"))
                    coq-prog-name "coqtop")
        (add-hook 'hack-local-variables-hook
                  (lambda ()
                    (should-not coq-use-project-file)
                    (should-not coq-compile-before-require)
                    (should-not coq-prog-args)
                    (should-not coq-load-path)
                    (should (equal coq-prog-name (expand-file-name "_opam/bin/rocq" root))))
                  nil t)
        (run-hooks 'hack-local-variables-hook))
      (with-temp-buffer
        (setq buffer-file-name (expand-file-name "Other.v" root))
        (my/rocq-setup-buffer)
        (should-not my/unimath--root)
        (should-not (eq (key-binding (kbd "C-c m")) #'my/unimath-build-file))
        (should coq-use-project-file)
        (should coq-compile-before-require)))))

(ert-deftest my/rocq-unimath-launch-uses-dune-and-compile-uses-the-same-switch ()
  (my/test-with-unimath (root file)
    (let* ((bin (expand-file-name "_opam/bin/" root))
           (dune (expand-file-name "dune" bin))
           (prefix (list "exec" "--switch" (directory-file-name root) "--" dune))
           launch build saved)
      (make-directory bin t)
      (dolist (program (list dune (expand-file-name "rocq" bin)))
        (write-region "" nil program nil 'silent)
        (set-file-modes program #o755))
      (with-temp-buffer
        (setq buffer-file-name file)
        (my/rocq-setup-buffer)
        (cl-letf (((symbol-function 'executable-find)
                   (lambda (name &optional _remote)
                     (and (equal name "opam") "/example/bin/opam")))
                  ((symbol-function 'save-buffer) (lambda () (setq saved t)))
                  ((symbol-function 'compile)
                   (lambda (command)
                     (should saved)
                     (should (equal default-directory root))
                     (setq build command))))
          (my/unimath--start-toplevel
           (lambda (&rest args) (setq launch args))
           "coq" "rocq" nil "top" "-emacs" "-type-in-type")
          (my/unimath-build-file)))
      (should (equal launch (append (list "coq" "/example/bin/opam" nil) prefix
                                    (list "rocq" "top" "--root" root
                                          "UniMath/Foundations/PartB.v" "--" "-emacs"))))
      (should (equal build
                     (concat "/example/bin/opam exec --switch "
                             (shell-quote-argument (directory-file-name root))
                             " -- " (shell-quote-argument dune)
                              " build --root " (shell-quote-argument root)
                              " " (shell-quote-argument "--display=short")
                              " UniMath/Foundations/PartB.vo"))))))

(ert-deftest my/rocq-incomplete-local-switch-does-not-fall-back-to-global-tools ()
  (my/test-with-unimath (root _file)
    (cl-letf (((symbol-function 'executable-find)
               (lambda (name &optional _remote) (concat "/example/bin/" name))))
      (should (equal (my/unimath--dune-command root) '("/example/bin/dune")))
      (make-directory (expand-file-name "_opam/bin" root) t)
      (should-error (my/unimath--dune-command root) :type 'user-error))))

(ert-deftest my/rocq-launch-outside-unimath-is-unchanged ()
  (with-temp-buffer
    (should (equal (my/unimath--start-toplevel #'list "coq" "coqtop" nil "-emacs")
                   '("coq" "coqtop" nil "-emacs")))
    (should-error (my/unimath-build-file) :type 'user-error)))

(ert-run-tests-batch-and-exit)
