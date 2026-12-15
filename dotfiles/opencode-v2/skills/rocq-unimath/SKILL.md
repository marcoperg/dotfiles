---
name: rocq-unimath
description: Use for Rocq (Coq) proof development in UniMath and SymplPadic, including interactive MCP goals, lemma search, and Dune checks.
---

# Rocq with UniMath

Work in the saved `.v` sources. In `~/fun/sympl-padic-workspace` the root
owns `_opam`, `_build`, and `dune-workspace`. The sources are beneath
`UniMath/UniMath/` and `sympl-padic-rocq/sympl-padic-rocq/`. In a standalone
UniMath checkout they are beneath `UniMath/`. Use Dune's load paths and
universe checking; avoid legacy `_CoqProject`, `-type-in-type` and global
`COQPATH` changes.

1. Use `rocq_open` with an absolute `file` and a `theorem` name, or omit
   `theorem` for the final open goal. This starts one fresh prover for that
   file, separate from Proof General. Reopen after edits or dependency builds.
2. Search the loaded environment with `rocq_search`, e.g. `query: "\"nattohz\""`
   or a type pattern. Use `rocq_step` for `Check`, `Print`, `Locate`, and
   `Print Assumptions`. If a lemma isn't imported, search the local UniMath
   sources and check what neighboring proofs import.
3. Use `rocq_step` for incremental sentences. Successful sentences before an
   error stay committed. `rocq_state` shows goals; `rocq_rollback` undoes
   sentences. `rocq_try` with `commit: "none"` compares alternatives without
   advancing. `rocq_check` starts a complete script over from the statement.
4. Follow nearby proof style. Keep computational witnesses transparent with
   `Defined.`; respect existing `Qed.` boundaries. Close explicitly. Preserve
   the statement and assumptions. Do not leave admits or add axioms.
5. Apply the proof to the source file and run `rocq_dune_build` on the saved
   `.v`. Interactive success alone doesn't check the file. The shell equivalent
   from the switch root is `opam exec --switch=. -- dune build path/to/File.vo`.
   The shared workspace's `./build` checks the completed dependencies but
   excludes the unfinished `nonsqueezing.v`; target its `.vo` separately.
