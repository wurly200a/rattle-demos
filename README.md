# rattle-demos

**English** | [日本語](README.ja.md)

Write-ups (in Japanese): <https://wurly200a.github.io/rattle-demos/> — how the compiler was bootstrapped in 16GB, why each bootstrap stage exists, and these demos.

Three versions of one small search function written in Rattle, plus a separate minimal example (`max/`). The three versions let you compare which of **code, contracts and proofs** you have to change when you change one of the others.

Rattle is a language that looks like Rust. You write a function's contract (`requires` / `ensures`) and its proofs in the proof assistant AnTT. **The compiler builds a program only once every contract is proved.** Nothing checks for out-of-bounds indices or overflow at run time. Instead, the compiler proves at compile time that they can't happen for any input.

## The three versions

Each version has a search function, `find(items, key)`, which looks for the position of `key` in the slice `items`.

| Version | What changed | Contract | Code | AnTT side |
|---|---|---|---|---|
| [`forward/`](forward) | The baseline | `hit`, `miss` | Searches from the front | An invariant and one proof |
| [`rev/`](rev) | **The code** (a refactoring) | Same | **Searches from the back** | **A rewritten invariant** and a different single proof |
| [`first/`](first) | **A stronger contract** | Adds **`first`** | Same | Nothing added |

What the clauses say:

```rust
ensures hit   { (i : ℕ) → result ≡ Some i → item_at items.now i ≡ Some key }                       // a returned position holds key
ensures first { (i : ℕ) → result ≡ Some i → (j : ℕ) → j < i → item_at items.now j ≢ Some key }    // and no earlier one does (first/ only)
ensures miss  { result ≡ None → (i : ℕ) → item_at items.now i ≢ Some key }                       // None means key is nowhere
```

`#[total]` also asks for a proof that the function never panics and always terminates. The compiler adds goals of its own as well: every `items[i]` is in bounds, and `i += 1` and `i -= 1` neither overflow nor underflow.

### Output

All three share the same `main`, which looks for 5, 1 and 8 in `[3, 1, 4, 1, 5, 9, 2, 6]`.

| | `find 5` | `find 1` (appears twice) | `find 8` |
|---|---|---|---|
| forward | index 4 | **index 1** (the first 1) | not found |
| rev | index 4 | **index 3** (the last 1) | not found |
| first | index 4 | **index 1** (the first 1) | not found |

`rev` gives a different answer from `forward`, yet both keep their contract, because `hit` and `miss` don't say that the position is the first one.

## 1. `forward/`: the baseline

```rust
let mut i = 0;
while i < items.len() {
    if items[i] == key { return Some(i); }
    i += 1;
}
None
```

The compiler doesn't guess what a loop does, so `proofs/Invariants.antt` gives it a **loop invariant** (a fact that holds on every pass) and a **measure** (a number that shrinks on every pass, which shows that the loop ends).

```antt
loop-i = λ now. (j : ℕ) → j < now.i → get_elem? now.items.now j ≢ Some now.key;   -- key is not before i
loop-i-measure = λ now. length now.items - now.i;                                    -- what is left shrinks
```

The default tactic leaves one goal (`miss`), which `proofs/Lib.antt` answers in one line.

```antt
find-returns-clause-miss known _ i found = grind (elements, known.loop-i.invariant i)
```

## 2. `rev/`: new code, same contract

```rust
let mut i = items.len();
while i > 0 {
    i -= 1;
    if items[i] == key { return Some(i); }
}
None
```

The search now runs the other way, so **the invariant runs the other way too**.

```antt
loop-i = λ now.
  (now.i ≤ length now.items.now)                                       -- i stays within the slice
  × ((j : ℕ) → now.i ≤ j → get_elem? now.items.now j ≢ Some now.key);  -- key is not at or after i
loop-i-measure = λ now. now.i;                                          -- i shrinks
```

- The `miss` proof of `forward` is no longer needed. The loop ends with i = 0, where the invariant already says that key is nowhere.
- Instead, one proof (`find-loop-i-init`) shows that the invariant holds on entry, where i is the length. A position that holds a value is below the length (the lemma `at_bound`), so no position at or after the length holds key.
- Bounds, the underflow of `i -= 1` and termination are proved automatically.

## 3. `first/`: a stronger contract, same code

This is `forward` with `ensures first` added. **Not a single line of proof was added.** The invariant of `forward`, "key is not before i", is exactly what `first` says.

## Rejected: `first` on top of `rev`

Add the `first` clause to the backward search of `rev`, and the compiler refuses to build it.

```
error: `find` has goals that its tactic doesn't prove
  --> rev/src/main.rt:10:1
    goal returns-then-items-key-clause-first, line 20 :
      ⟦(i : ℕ) → result ≡ Some i → (j : ℕ) → j < i → item_at items.now j ≢ Some key⟧
```

Search `[1, 1]` for 1 and the backward version returns 1, but index 0 holds 1 too, so the promise breaks. The compiler names the `return` (line 20) and the clause (`first`) that disagree.

**A contract's strength is the freedom that it leaves to the implementation.** The weaker contract (`hit` and `miss`) accepts a search in either direction, and the stronger one (with `first`) accepts only the forward search.

## `max/`: the smallest contract

A separate crate, unrelated to `find`. It shows a contract that the compiler proves with no help at all.

```rust
#[total]
fn max(x: u32, y: u32) -> u32
    ensures { result ≡ specs.larger x y }
{
    if x < y { y } else { x }
}
```

Contracts can't call Rattle functions, so what "the larger one" means is defined apart, in AnTT, in `max/specs/Lib.antt`:

```antt
abbrev pub larger : ℕ → ℕ → ℕ
larger x y = cond (ltb x y) y x
```

The proof is that the code's `max` and the spec's `larger` agree on both branches of the `if`. The default tactic finds it, so `max/proofs/Lib.antt` holds only the line that sets that tactic.

## Bugs to try

Edit `forward/src/main.rt` and run `bazel run //forward:forward.dev`.

| Bug | Goal that the compiler prints |
|---|---|
| `while i <= items.len()` (off by one) | `in_bounds-items : i < length` (out of bounds), `loop-i-smaller` (may not end) |
| `return Some(i + 1)` | `hit` doesn't hold |

No change to the proofs alone can make `i <= items.len()` build, because the code really does read out of bounds when key isn't in the slice. To make it build, you have to change how the function may be used, by adding a `requires { key is somewhere }`.

In `max/src/main.rt` (run `bazel run //max:max.dev`):

| Bug | Goal that the compiler prints |
|---|---|
| `if x < y { x } else { y }` (returns the smaller one) | `returns : result ≡ specs.larger x y` |
| `x + y` | `overflow_add-result : x + y < 2 ^ 32` (and `returns`) |

## Building

You need:
- x86-64 Linux on a CPU with AVX2, gcc, and [Bazelisk](https://github.com/bazelbuild/bazelisk) on your PATH as `bazel`
- Rattle's repository with a built compiler at `rattle/build/rattle` (see "Building from source" in Rattle's README)

Put Rattle's repository beside this one, named `rattle/`. If it is elsewhere, change `path` in `MODULE.bazel`.

```
parent/
├── rattle/            Rattle's repository (rattle/, antt/, x86-model/)
│   └── rattle/
│       └── build/rattle
└── rattle-demos/      this repository
```

```sh
bazel run //forward:forward      # check every proof, build and run
bazel run //rev:rev
bazel run //first:first
bazel run //max:max

bazel run //forward:forward.dev  # check only what changed, in seconds, and print the goals that are left
```

The first build also checks the proofs of Rattle's standard library, which takes a few minutes.

## Layout

```
forward/, rev/, first/
├── BUILD.bazel          rattle_binary (the crate is named after the folder)
├── src/main.rt          code and contracts
└── proofs/
    ├── Invariants.antt  loop invariants and measures
    └── Lib.antt         the default tactic and the handwritten proofs

max/
├── BUILD.bazel
├── src/main.rt
├── specs/Lib.antt       definitions that contracts use (`larger`)
└── proofs/Lib.antt      only the default tactic (max has no loop)
```

`docs/` holds the write-ups that GitHub Pages publishes (built with MkDocs), and `tools/lowmem/` the scripts that bootstrapped the compiler in 16GB.

The long `from ... use ...` block at the top of the files in `specs/` and `proofs/` is boilerplate that imports AnTT's basic names.

## License

Apache License 2.0 ([LICENSE](LICENSE)). See [NOTICE](NOTICE) for what is adapted from Rattle's documents.
