# max: いちばん小さな契約の例

[デモの詳しい解説](demos-guide.md) で扱う検索関数 `find` とは別の、小さな crate です。ループがないので、**約束（契約）と、それを証明すること**の関係だけを見られます。

コードは [`max/`](https://github.com/wurly200a/rattle-demos/tree/main/max) にあります。

## 1. 何をするプログラムか

`max(x, y)` は、2つの数のうち大きいほうを返します。

| 呼び出し | 結果 |
|---|---|
| `max(7, 42)` | `42` |
| `max(42, 7)` | `42` |
| `max(5, 5)` | `5` |

```sh
bazel run //max:max
# max(7, 42) = 42
# max(42, 7) = 42
# max(5, 5) = 5
```

## 2. ファイル構成

```mermaid
flowchart LR
    SRC["src/main.rt<br/>max と、その約束"] -- "約束が使う" --> SPEC["specs/Lib.antt<br/>larger の定義"]
    SRC -- "ゴール" --> C{"コンパイラ<br/>（自動証明）"}
    PRF["proofs/Lib.antt<br/>タクティクの指定だけ"] --> C
    C -- "全部証明できた" --> EXE(["実行ファイル"])
```

## 3. コードと約束

[`max/src/main.rt` 5〜11 行目](https://github.com/wurly200a/rattle-demos/blob/main/max/src/main.rt#L5-L11):

```rust
/// Promise: the result is the larger of x and y.
#[total]
fn max(x: u32, y: u32) -> u32
    ensures { result ≡ specs.larger x y }
{
    if x < y { y } else { x }
}
```

約束で使っている `larger` は、[`max/specs/Lib.antt` 15〜17 行目](https://github.com/wurly200a/rattle-demos/blob/main/max/specs/Lib.antt#L15-L17) で定義しています。

```antt
-- The larger of two numbers, as contracts see it.
abbrev pub larger : ℕ → ℕ → ℕ
larger x y = cond (ltb x y) y x
```

| 部分 | 意味 |
|---|---|
| `abbrev pub` | 公開する定義で、証明のときに中身まで見える（展開できる） |
| `larger : ℕ → ℕ → ℕ` | 型。「ℕ を2つ受け取って ℕ を返す」 |
| `larger x y = …` | 定義の本体 |
| `ltb x y` | `x < y` なら `true`（less than を Bool で返す） |
| `cond b A B` | `b` が `true` なら A、`false` なら B（`if` と同じ） |

**コードの `max` と、仕様の `larger` は別物です。** 約束の中では Rattle の関数を呼べないので、「大きいほう」の意味を数学の言葉で別に定義し、2つが一致することを証明します。

コンパイラは、`if` の2つの道それぞれについて、結果が `larger x y` と一致するかを確かめます。

```mermaid
flowchart TD
    IF{"x ＜ y ?"}
    IF -- "はい" --> A["コードは y を返す<br/>larger x y = cond true y x = y<br/>✔ 一致"]
    IF -- "いいえ" --> B["コードは x を返す<br/>larger x y = cond false y x = x<br/>✔ 一致"]
```

この程度なら自動証明が見つけてくれるので、**証明は1行も書いていません**。`#[total]`（panic せず必ず終わる）も、ループも割り算もないので自動で通ります。

[`max/proofs/Lib.antt`](https://github.com/wurly200a/rattle-demos/blob/main/max/proofs/Lib.antt) にあるのは、取り込みの定型文と、自動証明（タクティク）を指定する次の1行だけです。ループがないので、ループ不変条件のファイル（`Invariants.antt`）もありません。

```antt
pub ruleset default_tactic = (auto, append-nil, append_assoc)
```

## 4. わざとバグを入れると

[`max/src/main.rt`](https://github.com/wurly200a/rattle-demos/blob/main/max/src/main.rt) を書き換えて `bazel run //max:max.dev` を実行すると、コンパイラは次のように止めます。

| バグ | コンパイラが示すゴール | 意味 |
|---|---|---|
| `if x < y { x } else { y }`（小さいほうを返す） | `returns : result ≡ specs.larger x y` | 約束を守れていない |
| `x + y` | `overflow_add-result : x + y < 2 ^ 32`（と `returns`） | オーバーフローするかもしれない（値も大きいほうではない） |

```mermaid
flowchart TD
    B1["if x ＜ y { x } else { y }"] --> G1["x ＜ y のとき x を返すが<br/>larger x y = y<br/>✘ 一致しない"]
    B2["x + y"] --> G2["x + y が 2^32 以上になる入力がある<br/>✘ オーバーフローを否定できない"]
```

Rust なら、どちらも何も言われずにコンパイルされます。1つ目は間違った値を返し続け、2つ目は桁あふれしたときに初めて問題になります（デバッグビルドなら実行時に panic、リリースビルドなら黙って値が回り込む）。Rattle は、どちらもコンパイルの時点で止めます。

## 5. 次に読むもの

ループがある関数では、コンパイラに「ループの考え方（不変条件）」を教える必要があります。それを [デモの詳しい解説](demos-guide.md) の `find` で説明しています。
