# デモの解説

コードは [GitHub のリポジトリ](https://github.com/wurly200a/rattle-demos) にあります。

Rattle で書いた同じ小さな検索関数の3つの版と、それとは別の小さな例（`max/`）です。3つの版で、**コード、契約、証明**のうちどれを変えると、ほかのどれを変える必要があるのかを比べられます。

Rattle は Rust に似た言語です。関数の契約（`requires` / `ensures`）と証明を、証明支援系 AnTT で書きます。**コンパイラは、すべての契約を証明できたときだけプログラムをビルドします**。配列の範囲外アクセスやオーバーフローは実行時に検査されず、どんな入力でも起きないことをコンパイル時に証明します。

## 3つの版

どれも `find(items, key)` という検索関数を持っています。配列 `items` の中から `key` の位置を探す関数です。

| 版 | 何を変えたか | 契約 | コード | AnTT 側 |
|---|---|---|---|---|
| [`forward/`](https://github.com/wurly200a/rattle-demos/tree/main/forward) | 基準となる版 | `hit`, `miss` | 前から探す | 不変条件 ＋ 証明1つ |
| [`rev/`](https://github.com/wurly200a/rattle-demos/tree/main/rev) | **コードを変えた**（リファクタリング） | 同じ | **後ろから探す** | **不変条件を書き直し** ＋ 別の証明1つ |
| [`first/`](https://github.com/wurly200a/rattle-demos/tree/main/first) | **契約を強めた** | ＋ **`first`** | 同じ | 追加なし |

契約の意味:

```rust
ensures hit   { (i : ℕ) → result ≡ Some i → item_at items.now i ≡ Some key }                       // 返した位置には key がある
ensures first { (i : ℕ) → result ≡ Some i → (j : ℕ) → j < i → item_at items.now j ≢ Some key }    // それより前に key はない（first/ だけ）
ensures miss  { result ≡ None → (i : ℕ) → item_at items.now i ≢ Some key }                       // None なら key はどこにもない
```

さらに `#[total]` が付いているので、panic しないこと、必ず終わることも証明します。範囲外アクセスがないこと（`items[i]`）、オーバーフローやアンダーフローがないこと（`i += 1`、`i -= 1`）も、コンパイラが自動で証明の対象にします。

### 実行結果

3つとも `main` は同じで、`[3, 1, 4, 1, 5, 9, 2, 6]` から 5、1、8 を探します。

| | `find 5` | `find 1`（2回出てくる） | `find 8` |
|---|---|---|---|
| forward | index 4 | **index 1**（最初の 1） | not found |
| rev | index 4 | **index 3**（最後の 1） | not found |
| first | index 4 | **index 1**（最初の 1） | not found |

`rev` は `forward` と違う答えを返しますが、`hit` と `miss` は「最初の位置を返す」とは言っていないので、どちらも契約どおりです。

## 1. `forward/`: 基準となる版

```rust
let mut i = 0;
while i < items.len() {
    if items[i] == key { return Some(i); }
    i += 1;
}
None
```

コンパイラはループの考え方を推測しないので、`proofs/Invariants.antt` に**ループ不変条件**（毎周成り立つ事実）と**尺度**（毎周減る数。ループが終わることの根拠）を書きます。

```antt
loop-i = λ now. (j : ℕ) → j < now.i → get_elem? now.items.now j ≢ Some now.key;   -- i より前に key はない
loop-i-measure = λ now. length now.items - now.i;                                    -- 残りの要素数が減る
```

自動では証明しきれないゴールが1つ（`miss`）残るので、`proofs/Lib.antt` に1行の証明を書きます。

```antt
find-returns-clause-miss known _ i found = grind (elements, known.loop-i.invariant i)
```

## 2. `rev/`: コードを変え、契約はそのまま

```rust
let mut i = items.len();
while i > 0 {
    i -= 1;
    if items[i] == key { return Some(i); }
}
None
```

探す向きが逆になったので、**不変条件も逆向きに書き直します**。

```antt
loop-i = λ now.
  (now.i ≤ length now.items.now)                                       -- i は長さを超えない
  × ((j : ℕ) → now.i ≤ j → get_elem? now.items.now j ≢ Some now.key);  -- i 以降に key はない
loop-i-measure = λ now. now.i;                                          -- i が減る
```

- `forward` にあった `miss` の証明は要らなくなります。ループを抜けるときは i = 0 で、不変条件がそのまま「どこにも key はない」と言っているからです。
- 代わりに、ループに入る時点（i = 長さ）で不変条件が成り立つことの証明（`find-loop-i-init`）を1つ書きます。値がある位置は必ず長さより小さい（補題 `at_bound`）ので、長さ以上の位置に key はありません。
- 範囲外アクセス、`i -= 1` のアンダーフロー、ループが終わることは、自動で証明されます。

## 3. `first/`: 契約を強め、コードはそのまま

`forward` に `ensures first` を足しただけです。**証明は1行も足していません。** `forward` の不変条件「i より前に key はない」が、`first` の中身そのものだからです。

## 組み合わせると拒否される: `rev` に `first` を足す

後ろから探すコード（`rev`）に `first` の約束を足すと、コンパイラはビルドを拒否します。

```
error: `find` has goals that its tactic doesn't prove
  --> rev/src/main.rt:10:1
    goal returns-then-items-key-clause-first, line 20 :
      ⟦(i : ℕ) → result ≡ Some i → (j : ℕ) → j < i → item_at items.now j ≢ Some key⟧
```

`[1, 1]` で 1 を探すと、後ろから探す版は 1 を返します。それより前（0 番目）にも 1 があるので、約束を守れません。コンパイラは、どの `return`（20行目）がどの約束（`first`）を守れないかを示します。

**契約の強さは、実装に許す自由の幅です。** 弱い契約（`hit` と `miss`）なら前から探しても後ろから探しても通り、強い契約（`first` を足したもの）にすると前から探す実装しか通りません。

## `max/`: いちばん小さな契約の例

`find` とは関係のない、別の crate です。コンパイラが手助けなしで証明できる契約の例です。

```rust
#[total]
fn max(x: u32, y: u32) -> u32
    ensures { result ≡ specs.larger x y }
{
    if x < y { y } else { x }
}
```

契約の中では Rattle の関数を呼べないので、「大きいほう」の意味は `max/specs/Lib.antt` に AnTT で別に定義します。

```antt
abbrev pub larger : ℕ → ℕ → ℕ
larger x y = cond (ltb x y) y x
```

証明すべきことは、コードの `max` と仕様の `larger` が、`if` の両方の道で一致することです。既定のタクティクが自動で見つけるので、`max/proofs/Lib.antt` にはタクティクを指定する1行しかありません。

## 試せる「わざとのバグ」

`forward/src/main.rt` を書き換えて、`bazel run //forward:forward.dev` を実行してみてください。

| バグ | コンパイラが示すゴール |
|---|---|
| `while i <= items.len()`（1つずれ） | `in_bounds-items : i < length`（範囲外）、`loop-i-smaller`（終わらない） |
| `return Some(i + 1)` | `hit` が守れない |

`i <= items.len()` は、証明を書き換えるだけでは通せません。key が配列にない場合に、実際に範囲外を読むからです。通すには、`requires { key がどこかにある }` という前提を足して、関数の使い方そのものを変える必要があります。

`max/src/main.rt` では（`bazel run //max:max.dev` で確認）:

| バグ | コンパイラが示すゴール |
|---|---|
| `if x < y { x } else { y }`（小さいほうを返す） | `returns : result ≡ specs.larger x y` |
| `x + y` | `overflow_add-result : x + y < 2 ^ 32`（と `returns`） |

## ビルドの方法

必要なもの:
- x86-64 Linux（AVX2 対応 CPU）、gcc、[Bazelisk](https://github.com/bazelbuild/bazelisk) を `bazel` という名前で PATH に置いたもの
- Rattle のリポジトリと、ビルド済みのコンパイラ `rattle/build/rattle`（作り方は [コンパイラのビルド記録](build.md)）

Rattle のリポジトリを、このリポジトリの隣に `rattle/` という名前で置きます。別の場所に置く場合は、`MODULE.bazel` の `path` を書き換えます。

```
parent/
├── rattle/            Rattle のリポジトリ（rattle/、antt/、x86-model/）
│   └── rattle/
│       └── build/rattle
└── rattle-demos/      このリポジトリ
```

```sh
bazel run //forward:forward      # すべての証明をチェックしてビルドし、実行
bazel run //rev:rev
bazel run //first:first
bazel run //max:max

bazel run //forward:forward.dev  # 変更分の証明だけを数秒でチェック。残ったゴールを表示する
```

初回は Rattle の標準ライブラリの証明チェックが走るので、数分かかります。

## ファイル構成

```
forward/, rev/, first/
├── BUILD.bazel          rattle_binary（crate 名 = フォルダ名）
├── src/main.rt          コードと契約
└── proofs/
    ├── Invariants.antt  ループ不変条件と尺度
    └── Lib.antt         既定のタクティクと、手で書いた証明

max/
├── BUILD.bazel
├── src/main.rt
├── specs/Lib.antt       契約で使う定義（`larger`）
└── proofs/Lib.antt      既定のタクティクだけ（max にはループがない）
```

`docs/` は GitHub Pages で公開している解説（MkDocs でビルド）、`tools/lowmem/` はコンパイラを 16GB でビルドしたときのスクリプトです。

`specs/` と `proofs/` の先頭にある長い `from ... use ...` は、AnTT の基本的な名前を取り込む定型文です。

## ライセンス

Apache License 2.0（[LICENSE](https://github.com/wurly200a/rattle-demos/blob/main/LICENSE)）。Rattle の資料から取り入れた部分については [NOTICE](https://github.com/wurly200a/rattle-demos/blob/main/NOTICE) を参照してください。
