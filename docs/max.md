# 1. max: Rattle の基本

2つの数の大きいほうを返す関数 `max` を使って、Rattle の基本を説明します。ループのない小さな関数なので、**約束（契約）を書き、コンパイラがそれを証明する**という流れだけを見られます。

ループのある関数と、コードや約束を変えたときに何が起きるかは、次のページ [2. find: ループの証明と、約束の変更](find.md) で扱います。

コードは [`max/`](https://github.com/wurly200a/rattle-demos/tree/main/max) にあります。リンクは GitHub の該当行を指しています。

---

## 1. Rattle とは

Rattle は Rust に似た言語です。普通の Rust と違うのは、関数に**約束**を書けて、コンパイラがその約束を**証明できたときだけ**プログラムをビルドすることです。

```mermaid
flowchart LR
    CODE["コード<br/>（Rust に似た書き方）"] --> C{"コンパイラ"}
    PROMISE["約束<br/>（AnTT で書く）"] --> C
    C -- "どんな入力でも<br/>約束を守ると証明できた" --> EXE(["実行ファイル"])
    C -- "証明できない" --> ERR(["コンパイルエラー"])
```

約束は、証明支援系 **AnTT** の言葉で書きます。証明も AnTT で書きますが、簡単なものはコンパイラが自動で見つけます。

Rattle が証明するのは、自分で書いた約束だけではありません。配列の範囲外アクセスやオーバーフローも、実行時に検査するのではなく、**どんな入力でも起きないこと**をコンパイル時に証明します。

## 2. 何をするプログラムか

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

（動かすための準備は、このページの最後の「動かし方」にあります。）

## 3. コード全体と、Rust の書き方

[`max/src/main.rt`](https://github.com/wurly200a/rattle-demos/blob/main/max/src/main.rt) の全体です。

```rust
#![targets("x86_64-linux")]

//! The smallest contract: the compiler proves it without a single line of proof.

/// Promise: the result is the larger of x and y.
#[total]
fn max(x: u32, y: u32) -> u32
    ensures { result ≡ specs.larger x y }
{
    if x < y { y } else { x }
}

#[unconfined]
fn main() {
    println!("max(7, 42) = {}", max(7, 42));
    println!("max(42, 7) = {}", max(42, 7));
    println!("max(5, 5) = {}", max(5, 5));
}
```

### 3.1 Rust と同じ書き方

| 書き方 | 意味 |
|---|---|
| `fn 名前(引数: 型, …) -> 戻り値の型 { … }` | 関数の定義 |
| `u32` | 0 以上の 32 ビット整数（0〜4294967295） |
| `if 条件 { A } else { B }` | 条件で分かれる。**式**なので値を持つ |
| 本体の最後の式（`;` なし） | そのまま関数の戻り値になる。`return` を書かなくてよい |
| `println!("… {} …", x)` | 文字列を出力する。`{}` の所に `x` が入る。`!` が付くのはマクロ |
| `#[名前]` / `#![名前]` | 次の関数に付ける属性 / ファイル（crate）全体に付ける属性 |
| `//` / `///` / `//!` | コメント / 次の関数の説明 / ファイル全体の説明 |

`max` の本体 `if x < y { y } else { x }` は、`x < y` なら `y`、そうでなければ `x` という値になり、それが戻り値です。

### 3.2 Rattle で増えた書き方

| 書き方 | 意味 |
|---|---|
| `ensures { … }` | 関数が**返るときに必ず成り立つ**ことの約束。`{ }` の中は AnTT の式で、実行はされない |
| `#[total]` | panic せず、必ず終わる、という約束 |
| `#[unconfined]` | 自由に入出力してよい（`println!` に必要）。代わりに、この関数は何も約束できない |
| `#![targets("x86_64-linux")]` | 64 ビットの x86 Linux 向け、という宣言 |

`main` は `println!` を使うので `#[unconfined]` です。約束を持つのは `max` のほうです。

## 4. 約束を読む

```rust
fn max(x: u32, y: u32) -> u32
    ensures { result ≡ specs.larger x y }
```

| 部分 | 意味 |
|---|---|
| `result` | 戻り値（`ensures` の中だけで使える） |
| `≡` | 等しい |
| `specs.larger` | 自分の `specs/` で定義した `larger` |
| `larger x y` | `larger` に `x` と `y` を渡したもの。AnTT の関数呼び出しは、カッコもカンマも使わない |

日本語にすると「戻り値は、`larger x y` に等しい」です。

### 4.1 `larger` はどこにあるのか

約束の中では Rattle の関数を呼べません。そこで、「大きいほう」が何を意味するかを AnTT で別に定義します。[`max/specs/Lib.antt` 15〜17 行目](https://github.com/wurly200a/rattle-demos/blob/main/max/specs/Lib.antt#L15-L17):

```antt
-- The larger of two numbers, as contracts see it.
abbrev pub larger : ℕ → ℕ → ℕ
larger x y = cond (ltb x y) y x
```

| 部分 | 意味 |
|---|---|
| `-- …` | コメント |
| `abbrev pub` | 公開する定義で、証明のときに中身まで見える（展開できる） |
| `larger : ℕ → ℕ → ℕ` | 型。「自然数 ℕ を2つ受け取って ℕ を返す」。約束の中では `u32` も自然数として扱う |
| `larger x y = …` | 定義の本体 |
| `ltb x y` | `x < y` なら `true`（less than を Bool で返す） |
| `cond b A B` | `b` が `true` なら A、`false` なら B（`if` と同じ） |

**コードの `max` と、仕様の `larger` は別物です。** 中身は同じに見えますが、`max` は実行される Rattle のコード、`larger` は約束の中でだけ使う数学的な定義です。約束は「この2つがいつも一致する」と言っています。

```mermaid
flowchart LR
    subgraph RT["src/main.rt（Rattle）"]
        MAX["max<br/>実行されるコード"]
    end
    subgraph AN["specs/Lib.antt（AnTT）"]
        LG["larger<br/>「大きいほう」の定義"]
    end
    MAX <-- "ensures: いつも一致する" --> LG
```

## 5. コンパイラは何を証明するのか

コンパイラは、約束とコードから、証明しなければならないこと（**ゴール**）を抜き出します。`max` では次の2つです。

| ゴール | どこから |
|---|---|
| 戻り値が `larger x y` に等しい | `ensures` |
| panic せず、必ず終わる | `#[total]` |

1つ目は、`if` の2つの道それぞれについて確かめます。

```mermaid
flowchart TD
    IF{"x ＜ y ?"}
    IF -- "はい" --> A["コードは y を返す<br/>larger x y = cond true y x = y<br/>✔ 一致"]
    IF -- "いいえ" --> B["コードは x を返す<br/>larger x y = cond false y x = x<br/>✔ 一致"]
```

2つ目は、ループも割り算も足し算もないので明らかです。

どちらもコンパイラの**自動証明（タクティク）**が見つけるので、**証明は1行も書いていません**。

## 6. crate のファイル構成

Rattle のプログラム（crate）は、次のファイルでできています。

```mermaid
flowchart TD
    SRC["src/main.rt<br/>コードと約束"]
    SPEC["specs/Lib.antt<br/>約束で使う言葉"]
    INV["proofs/Invariants.antt<br/>ループの手がかり"]
    PRF["proofs/Lib.antt<br/>証明"]
    SRC --> GOAL
    SPEC --> GOAL
    INV --> GOAL
    PRF --> GOAL
    GOAL{"コンパイラ: ゴールを抜き出し<br/>すべて証明できたか確かめる"}
    GOAL -- "はい" --> EXE(["実行ファイル"])
    GOAL -- "1つでも残る" --> ERR(["コンパイルエラー<br/>残ったゴールを表示"])
```

| ファイル | 要るとき | `max/` では |
|---|---|---|
| `BUILD.bazel` | いつも | `rattle_binary(name = "max", …)`。crate 名はフォルダ名と同じ |
| `src/main.rt` | いつも | `max` と `main` |
| `specs/Lib.antt` | 約束の中で自分で定義した言葉を使うとき | `larger` |
| `proofs/Invariants.antt` | ループがあるとき | なし（ループがない） |
| `proofs/Lib.antt` | いつも（自動証明の指定） | 指定の1行だけ |

- **読む人に必要なのは、`src/` の約束と `specs/` だけです。** プログラムが何を約束しているかは、そこを読めばわかります。
- `proofs/` が正しいかはコンパイラがチェックするので、人が読んで確かめる必要はありません。

### 6.1 `proofs/Lib.antt`

[`max/proofs/Lib.antt`](https://github.com/wurly200a/rattle-demos/blob/main/max/proofs/Lib.antt) の中身は、取り込みの定型文と、自動証明を指定する次の1行だけです。

```antt
pub ruleset default_tactic = (auto, append-nil, append_assoc)
```

「すべてのゴールを、まずこの規則の集まりで自動証明してみる」という指定です。`auto` が標準の規則の集まりです。

### 6.2 先頭の長い `from … use …`

`specs/` と `proofs/` のファイルの先頭には、長い取り込みがあります（[`max/proofs/Lib.antt` 1〜17 行目](https://github.com/wurly200a/rattle-demos/blob/main/max/proofs/Lib.antt#L1-L17)）。

```antt
from RattleGenerated.Prelude use ThisTarget
mod proofs ⦃this_target : ThisTarget⦄ where

from Rattle.core.specs.Lemmas.Auto use auto
from Prim.Native.Nat use suc, zero
from RattleGenerated.Prelude use
    Bool, Err, List, None, …, ℕ, …, ◌≡◌, ◌≢◌, ◌≤◌, …
…
```

- AnTT のファイルは、`ℕ` や `≡` さえも自動では取り込みません。そのため、よく使う名前をまとめて取り込む定型文を貼っています（Rattle のスキル説明にあるもの）。使わない名前があっても問題ありません。
- `◌≡◌` は演算子 `≡` の名前です（`◌` が引数の位置）。
- `proofs/` の最初の2行は、証明のファイルに付ける決まり文句です。

## 7. 証明の進め方

約束を書いたら、まず `.dev` 付きで実行します。自動で証明できなかったゴールが表示されます。

```mermaid
sequenceDiagram
    actor U as あなた
    participant C as コンパイラ
    participant T as 自動証明（タクティク）
    U->>C: コードと約束を書いて bazel run //max:max.dev
    C->>C: ゴールを抜き出す
    C->>T: 各ゴールを自動で証明させる
    T-->>C: ほとんどは証明できる
    C-->>U: 残ったゴールを、その場で分かっている事実と一緒に表示
    alt ゴールが成り立たない（バグ）
        U->>U: コードか約束を直す
    else ゴールは正しいが、自動では証明できない
        U->>U: proofs/ に証明を書く
    end
    U->>C: もう一度実行
    C-->>U: 「passes its trial」→ bazel run //max:max で本番のビルド
```

| コマンド | すること |
|---|---|
| `bazel run //max:max.dev` | 変わった部分の証明だけを数秒でチェックし、残ったゴールを表示する |
| `bazel run //max:max` | すべての証明をチェックし、ビルドして実行する |

`max` は、最初の `.dev` で何も残りませんでした。証明を書く場面は [find のページ](find.md) で出てきます。

## 8. わざとバグを入れてみる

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

**証明をどう書いても、守れない約束は証明できません。** バグを直すか、約束を変えるしかありません。

## 9. 動かし方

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
cd rattle-demos
bazel run //max:max          # すべての証明をチェックしてビルドし、実行
bazel run //max:max.dev      # 変わった部分だけを数秒でチェック
```

初回は Rattle の標準ライブラリの証明チェックが走るので、数分かかります。

---

## 次に読むもの

`max` にはループがありませんでした。ループがあると、コンパイラは「ループが何をしているか」を自分では推測しないので、**ループの考え方（不変条件）**を教える必要があります。また、コードや約束を変えたときに、ほかの何を変える必要があるかも気になります。

それを、検索関数 `find` の3つの版で見るのが [2. find: ループの証明と、約束の変更](find.md) です。
