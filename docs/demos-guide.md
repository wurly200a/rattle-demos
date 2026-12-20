# デモの詳しい解説

[デモの解説](demos.md) の拡充版です。プログラムが何をするものか、Rust の書き方、AnTT のコードの読み方を、実際のコードを示しながら説明します。

コードへのリンクは、GitHub の [wurly200a/rattle-demos](https://github.com/wurly200a/rattle-demos) の該当行を指しています。

---

## 1. このプログラムは何をするのか

デモのプログラムには、関数が2つあります。

| 関数 | すること | 例 |
|---|---|---|
| `max(x, y)` | 2つの数のうち、大きいほうを返す | `max(7, 42)` → `42` |
| `find(items, key)` | 数の並び `items` の中から `key` を探し、見つかった位置（0 から数える）を返す。なければ「なし」を返す | `find([3, 1, 4, 1, 5, 9, 2, 6], 5)` → 位置 `4` |

どちらも、プログラミングの最初に習うような簡単な関数です。デモの目的は関数そのものではなく、**簡単な関数に「正しく動く」ことの証明を付けると、どうなるか**を見せることです。

### `find` の動き

`forward` 版の `find` は、先頭から1つずつ見ていきます。

```mermaid
flowchart TD
    S(["find(items, key) の開始"]) --> I["i = 0"]
    I --> C{"i ＜ 要素数 ?"}
    C -- "はい" --> E{"items[i] は key ?"}
    E -- "はい" --> R1(["位置 i を返す: Some(i)"])
    E -- "いいえ" --> N["i を 1 増やす"]
    N --> C
    C -- "いいえ（最後まで見た）" --> R2(["「なし」を返す: None"])
```

`[3, 1, 4, 1, 5, 9, 2, 6]` から `5` を探すと、次のようになります。

```mermaid
flowchart LR
    A0["0: 3"] --> A1["1: 1"] --> A2["2: 4"] --> A3["3: 1"] --> A4["4: 5 ✔"]
    A4 -.- A5["5: 9"] -.- A6["6: 2"] -.- A7["7: 6"]
    style A4 fill:#c8f7c5,stroke:#2e7d32
    style A5 fill:#f5f5f5,stroke:#bdbdbd,color:#9e9e9e
    style A6 fill:#f5f5f5,stroke:#bdbdbd,color:#9e9e9e
    style A7 fill:#f5f5f5,stroke:#bdbdbd,color:#9e9e9e
```

位置 0 から順に比べ、位置 4 で見つかったので `4` を返します（灰色の位置 5〜7 は見ません）。`8` を探した場合は最後まで見つからないので、「なし」を返します。

### 3つの版の違い

同じ `find` を、3通りに書いています。

```mermaid
flowchart TB
    F["forward<br/>前から探す<br/>約束: hit, miss"]
    R["rev<br/>後ろから探す<br/>約束: hit, miss（同じ）"]
    FI["first<br/>前から探す（同じ）<br/>約束: hit, first, miss"]
    F -- "コードだけ変える" --> R
    F -- "約束だけ強める" --> FI
    R -. "rev に first を足すと…<br/>コンパイルできない" .-> X(["✘"])
```

| | [`forward`](https://github.com/wurly200a/rattle-demos/tree/main/forward) | [`rev`](https://github.com/wurly200a/rattle-demos/tree/main/rev) | [`first`](https://github.com/wurly200a/rattle-demos/tree/main/first) |
|---|---|---|---|
| `find 1`（1 は位置 1 と 3 にある） | 1 | **3** | 1 |

---

## 2. Rust の書き方（このデモに出てくるものだけ）

Rattle のコードは、ほぼ Rust と同じ書き方です。デモに出てくる書き方は多くありません。

### 2.1 関数と型

```rust
fn max(x: u32, y: u32) -> u32 {
    if x < y { y } else { x }
}
```

| 書き方 | 意味 |
|---|---|
| `fn 名前(引数: 型, …) -> 戻り値の型 { … }` | 関数の定義 |
| `u32` | 0 以上の 32 ビット整数（0〜4294967295） |
| `usize` | 0 以上の整数で、配列の位置や長さに使う（64 ビットのマシンでは 64 ビット） |
| `if 条件 { A } else { B }` | 条件で分かれる。**式**なので値を持ち、最後に書いた式がそのまま関数の戻り値になる（`return` を書かなくてよい） |

### 2.2 配列とスライス

```rust
let items = [3, 1, 4, 1, 5, 9, 2, 6];   // 配列
find(&items, 5)                         // & を付けて「貸す」
fn find(items: &[u32], key: u32) -> Option<usize>
```

| 書き方 | 意味 |
|---|---|
| `[3, 1, 4, …]` | 配列 |
| `&[u32]` | 「`u32` の並び（スライス）を読むために借りたもの」。`&` は借用（参照）で、中身をコピーせずに渡す。借りた側は読むだけで、書き換えられない |
| `&items` | 配列 `items` を貸す |
| `items.len()` | 要素の数 |
| `items[i]` | 位置 `i` の要素。Rust では範囲外だと実行時に panic する。**Rattle では、範囲内であることをコンパイル時に証明する** |

### 2.3 変数とループ

```rust
let mut i = 0;
while i < items.len() {
    …
    i += 1;
}
```

| 書き方 | 意味 |
|---|---|
| `let x = …` | 変数を作る。あとから変えられない |
| `let mut x = …` | 変えられる変数を作る |
| `while 条件 { … }` | 条件が成り立つ間、くり返す |
| `i += 1` / `i -= 1` | 1 増やす / 1 減らす。**Rattle では、オーバーフローやアンダーフローしないことを証明する** |

### 2.4 「あるかもしれないし、ないかもしれない」: `Option`

```rust
return Some(i);   // 位置 i で見つかった
None              // 見つからなかった
```

`Option<usize>` は「`usize` の値が1つある（`Some(値)`）か、何もない（`None`）か」を表す型です。`null` の代わりに使います。受け取る側は `match` で場合分けします。

```rust
match find(&items, 5) {
    Some(i) => println!("find 5: at index {}", i),
    None => println!("find 5: not found"),
}
```

`match` は、値の形ごとに処理を書き分けます。`Some(i)` の場合は、中身を `i` という名前で取り出して使えます。

### 2.5 そのほか

| 書き方 | 意味 |
|---|---|
| `println!("… {} …", x)` | 文字列を出力する。`{}` の所に `x` が入る。`!` が付くのはマクロ |
| `#[名前]` | 次の関数などに付ける属性 |
| `#![名前]` | ファイル（crate）全体に付ける属性 |
| `// …` | コメント |
| `/// …` | 次の関数の説明（ドキュメントコメント） |
| `//! …` | ファイル全体の説明 |

### 2.6 Rattle で増えた書き方

| 書き方 | 意味 |
|---|---|
| `ensures 名前 { … }` | 関数が**返るときに必ず成り立つ**ことの約束。`{ }` の中は AnTT の式で、実行はされない |
| `requires 名前 { … }` | 関数を**呼ぶ前に成り立っている必要がある**こと。呼ぶ側が証明する |
| `#[total]` | panic せず、必ず終わる、という約束 |
| `#[unconfined]` | 自由に入出力してよい（`println!` に必要）。代わりに何も約束できない |
| `#![targets("x86_64-linux")]` | 64 ビットの x86 Linux 向け。`usize` を 64 ビットとして証明してよい |
| `ghost { … };` | 約束の中で使う名前を取り込む。証明の中だけで使われ、実行ファイルには残らない |

---

## 3. Rattle の crate の作り

```mermaid
flowchart LR
    subgraph you["あなたが書くもの"]
        SRC["src/main.rt<br/>コードと約束（Rattle）"]
        SPEC["specs/Lib.antt<br/>約束で使う言葉の定義（AnTT）"]
        INV["proofs/Invariants.antt<br/>ループの不変条件（AnTT）"]
        PRF["proofs/Lib.antt<br/>証明（AnTT）"]
    end
    subgraph gen["コンパイラが作るもの"]
        GOAL["ゴールの一覧<br/>（needs / given）"]
    end
    SRC -- "約束が使う" --> SPEC
    SRC -- "コンパイラが<br/>証明すべきことを抜き出す" --> GOAL
    INV -- "given を埋める" --> GOAL
    PRF -- "needs に答える" --> GOAL
    GOAL --> CHK{"antt が<br/>すべてチェック"}
    CHK -- "全部 OK" --> EXE(["実行ファイル"])
    CHK -- "1つでも残る" --> ERR(["コンパイルエラー<br/>残ったゴールを表示"])
```

- **読む人に必要なのは `src/` の約束と `specs/` だけです。** そのプログラムが何を約束しているかは、そこを読めばわかります。
- `proofs/` が正しいかは、コンパイラ（内部の antt）がチェックするので、人が読んで確かめる必要はありません。
- コンパイラは、約束（`ensures`）だけでなく、コードからも証明すべきこと（**ゴール**）を自動で抜き出します。

### 証明の進め方

```mermaid
sequenceDiagram
    actor U as あなた
    participant C as コンパイラ
    participant T as 自動証明（タクティク）
    U->>C: コードと約束を書いて bazel run //forward:forward.dev
    C->>C: ゴールを抜き出す（約束・範囲内・オーバーフロー・停止など）
    C->>T: 各ゴールを自動で証明させる
    T-->>C: ほとんどは証明できる
    C-->>U: 残ったゴールを、その場で分かっている事実と一緒に表示
    alt ゴールが正しくない（バグ）
        U->>U: コード・約束・不変条件を直す
    else ゴールは正しい
        U->>U: proofs/ に証明を書く
    end
    U->>C: もう一度実行
    C-->>U: 「passes its trial」→ bazel run で本番ビルド
```

---

## 4. AnTT の読み方（このデモに出てくるものだけ）

AnTT は証明支援系で、Agda に似た書き方をします。約束（`ensures` の中身）と、`specs/`・`proofs/` のファイルが AnTT です。

### 4.1 記号

| AnTT | 読み方 | 例 |
|---|---|---|
| `ℕ` | 自然数（0, 1, 2, …）。約束の中では `u32` も `usize` もこれになる | `(i : ℕ)` |
| `≡` | 等しい | `result ≡ Some i` |
| `≢` | 等しくない（「等しいと仮定すると矛盾する」という意味） | `item_at items.now i ≢ Some key` |
| `A → B` | A ならば B | `result ≡ None → …` |
| `(i : ℕ) → P` | **すべての** 自然数 i について P | `(i : ℕ) → item_at items.now i ≢ Some key` |
| `A × B` | A かつ B | `(i ≤ length) × (…)` |
| `(j : ℕ) × P` | P となる j が**存在する** | `(j : ℕ) × (item_at items.now j ≡ Some key)` |
| `λ x. 式` | 関数（Rust の `|x| 式`） | `λ now. now.i` |
| `f x y` | 関数呼び出し。カッコもカンマも使わない | `larger x y` |
| `-- …` | コメント | |

### 4.2 約束の中で使える名前

| 名前 | 意味 |
|---|---|
| 引数の名前（`x`、`key` など） | その引数の値 |
| `result` | 戻り値（`ensures` の中だけ） |
| `items.now` | 参照 `&[u32]` が指している中身（数のリスト） |
| `specs.名前` | 自分の `specs/` で定義したもの |
| `item_at list i` | リストの i 番目。あれば `Some 値`、範囲外なら `None` |

### 4.3 約束を日本語に直す

[`forward/src/main.rt` 18〜20 行目](https://github.com/wurly200a/rattle-demos/blob/main/forward/src/main.rt#L18-L20):

```rust
fn find(items: &[u32], key: u32) -> Option<usize>
    ensures hit { (i : ℕ) → result ≡ Some i → item_at items.now i ≡ Some key }
    ensures miss { result ≡ None → (i : ℕ) → item_at items.now i ≢ Some key }
```

| 約束 | AnTT | 日本語 |
|---|---|---|
| `hit` | `(i : ℕ) → result ≡ Some i → item_at items.now i ≡ Some key` | どんな i でも、結果が「位置 i」なら、items の i 番目は key である |
| `miss` | `result ≡ None → (i : ℕ) → item_at items.now i ≢ Some key` | 結果が「なし」なら、どんな i でも、items の i 番目は key ではない |

この2つで、「`find` は正しい検索関数である」ことを言い表せます。

```mermaid
flowchart TD
    R{"find の結果は？"}
    R -- "Some(i)" --> H["hit: items[i] は本当に key"]
    R -- "None" --> M["miss: items のどこにも key はない"]
```

---

## 5. `max`: 自動で証明できる例

[`forward/src/main.rt` 7〜13 行目](https://github.com/wurly200a/rattle-demos/blob/main/forward/src/main.rt#L7-L13):

```rust
/// Promise: the result is the larger of x and y.
#[total]
fn max(x: u32, y: u32) -> u32
    ensures { result ≡ specs.larger x y }
{
    if x < y { y } else { x }
}
```

約束で使っている `larger` は、[`forward/specs/Lib.antt` 15〜17 行目](https://github.com/wurly200a/rattle-demos/blob/main/forward/specs/Lib.antt#L15-L17) で定義しています。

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

---

## 6. `find`: ループには手助けが要る

[`forward/src/main.rt` 15〜30 行目](https://github.com/wurly200a/rattle-demos/blob/main/forward/src/main.rt#L15-L30):

```rust
#[total]
fn find(items: &[u32], key: u32) -> Option<usize>
    ensures hit { … }
    ensures miss { … }
{
    let mut i = 0;
    while i < items.len() {
        if items[i] == key {
            return Some(i);
        }
        i += 1;
    }
    None
}
```

### 6.1 コンパイラが証明しようとすること

約束の `hit` と `miss` のほかに、コンパイラはコードから次のゴールを自動で抜き出します。

```mermaid
flowchart LR
    ROOT(("find の<br/>ゴール"))
    ROOT --> K1["約束"]
    K1 --> G1["hit"]
    K1 --> G2["miss"]
    ROOT --> K2["コードから自動で"]
    K2 --> G3["items[i] が範囲内"]
    K2 --> G4["i += 1 がオーバーフローしない"]
    ROOT --> K3["total から"]
    K3 --> G5["ループが必ず終わる"]
    ROOT --> K4["ループの不変条件"]
    K4 --> G6["最初に成り立つ"]
    K4 --> G7["1周しても保たれる"]
```

### 6.2 ループ不変条件: ループについての「手がかり」

コンパイラは、ループが何をしているかを自分で推測しません。そこで、**ループの考え方**を書いて渡します。[`forward/proofs/Invariants.antt` 19〜24 行目](https://github.com/wurly200a/rattle-demos/blob/main/forward/proofs/Invariants.antt#L19-L24):

```antt
-- Everything before i has been checked and isn't key, and i moves toward the end.
abbrev pub find {𝓁} : find-given {𝓁, _}
find = record {
  loop-i = λ now. (j : ℕ) → j < now.i → get_elem? now.items.now j ≢ Some now.key;
  loop-i-measure = λ now. length now.items - now.i;
}
```

| 部分 | 意味 |
|---|---|
| `find {𝓁} : find-given {𝓁, _}` | 関数 `find` についての手がかりを書く。`find-given` はコンパイラが作った型で、埋めるべき欄が決まっている。`{𝓁}` は決まり文句 |
| `record { 欄 = 値; … }` | 欄に値を入れたもの（Rust の構造体の値のようなもの） |
| `loop-i` | ループの**不変条件**。ループの名前は、条件の最初の変数 `i` から自動で決まる |
| `λ now. …` | `now` は、その時点の変数の値をまとめたもの（`now.i`、`now.key`、`now.items.now`） |
| `(j : ℕ) → j < now.i → get_elem? now.items.now j ≢ Some now.key` | 「i より前のどの位置 j にも、key はない」 |
| `loop-i-measure` | ループの**尺度**。1周ごとに必ず減る自然数で、ループが終わることの根拠になる |
| `length now.items - now.i` | 残りの要素数 |

不変条件は「ループの各周の始まりで、いつも成り立っていること」です。

```mermaid
flowchart LR
    P0["0<br/>済: key でない"] --- P1["1<br/>済: key でない"] --- P2["2<br/>済: key でない"] --- P3["3 ← i<br/>これから"] --- P4["4<br/>未"] --- P5["…"]
    style P0 fill:#e0e0e0,stroke:#9e9e9e
    style P1 fill:#e0e0e0,stroke:#9e9e9e
    style P2 fill:#e0e0e0,stroke:#9e9e9e
```

灰色の部分（i より前）について「key はない」と言っているのが、不変条件です（図は i = 3 の時点）。

コンパイラは、不変条件について次の3つを確かめます。

```mermaid
stateDiagram-v2
    state "入口（i = 0）" as Entry
    state "周の始まり" as Top
    state "items[i] と key を比べる" as Cmp
    state "見つかった" as Found
    state "ループを抜けた" as Exit
    [*] --> Entry
    Entry --> Top: ① 最初に成り立つか
    Top --> Cmp: i ＜ len
    Cmp --> Found: 等しい
    Found --> [*]: return Some(i) で hit を確かめる
    Cmp --> Top: 違う、i += 1 → ② 保たれるか
    Top --> Exit: i ≥ len
    Exit --> [*]: return None で ③ 不変条件から miss を導く
```

- ① i = 0 なら「0 より前」は空なので、不変条件は成り立つ。
- ② 位置 i も key でないことを確かめたので、「i + 1 より前」にも key はない。
- ③ ループを抜けたときには、全部の位置を調べ終わっている。

尺度 `length - i` は、`i += 1` のたびに1ずつ減ります。自然数は無限には減れないので、ループは必ず終わります。

### 6.3 自動では足りなかった1つのゴールへの答え

ここまで書いて `bazel run //forward:forward.dev` を実行すると、ほとんどのゴールは自動で証明され、**1つだけ**残りました。

```text
goal returns-clause-miss, line 29 : ⟦result ≡ None → (i : ℕ) → item_at items.now i ≢ Some key⟧
```

`None` を返す場所（29 行目）で、`miss` の約束が成り立つことです。その答えが [`forward/proofs/Lib.antt` 20〜24 行目](https://github.com/wurly200a/rattle-demos/blob/main/forward/proofs/Lib.antt#L20-L24) です。

```antt
pub ruleset default_tactic = (auto, append-nil, append_assoc)

-- "None means key is nowhere": the loop ran to the end, and its invariant covers every index.
pub find-returns-clause-miss {𝓁} : find-returns-clause-miss-goal {𝓁}
find-returns-clause-miss known _ i found = grind (elements, known.loop-i.invariant i)
```

| 部分 | 意味 |
|---|---|
| `pub ruleset default_tactic = (…)` | すべてのゴールを、まずこの自動証明（タクティク）で試す。`auto` は標準の規則の集まり |
| `find-returns-clause-miss` | 答えるゴールの名前。コンパイラの表示をそのまま使う |
| `: find-returns-clause-miss-goal {𝓁}` | その型。コンパイラが作った「証明すべき命題」 |
| `known` | その場所で分かっている事実の一覧（コンパイラが表示してくれる） |
| `_` | 「result は None」という前提。今回は使わないので捨てる |
| `i` | 約束の「どんな i でも」の i |
| `found` | 「i 番目は key だ」という仮定。`≢` は「等しいと仮定すると矛盾」なので、これから矛盾を導けば証明になる |
| `grind (…)` | 渡した事実を使って、自動で証明（ここでは矛盾）を探す |
| `elements` | リストの要素についての補題の集まり（「長さ以上の位置には何もない」など） |
| `known.loop-i.invariant i` | 不変条件を、この i について使う |

`grind` が見つけた証明の考え方は、次のとおりです。ループを抜けたときの i を i' と書きます。

```mermaid
flowchart TD
    G["示したいこと: 位置 i に key はない<br/>（found:「i に key がある」から矛盾を導く）"]
    G --> K["ループを抜けた → len ≤ i'"]
    K --> Q{"i ＜ i' ?"}
    Q -- "はい" --> A["不変条件: i' より前に key はない<br/>→ found と矛盾 ✔"]
    Q -- "いいえ（i ≥ i' ≥ len）" --> B["elements: 長さ以上の位置には何もない（None）<br/>→ found（Some key）と矛盾 ✔"]
```

`hit` のほうは、`return Some(i)` の直前で `items[i] == key` を確かめているので、自動で証明できました。

### 6.4 先頭の長い `from … use …`

`specs/` と `proofs/` のファイルの先頭には、長い取り込みがあります（[例: `forward/proofs/Lib.antt` 1〜18 行目](https://github.com/wurly200a/rattle-demos/blob/main/forward/proofs/Lib.antt#L1-L18)）。

```antt
from RattleGenerated.Prelude use ThisTarget
mod proofs ⦃this_target : ThisTarget⦄ where

from Rattle.core.specs.Lemmas.Auto use auto
from Rattle.forward.crate.needs use find-returns-clause-miss-goal
from Prim.Native.Nat use suc, zero
from RattleGenerated.Prelude use
    Bool, Err, List, None, …, ℕ, …, ◌≡◌, ◌≢◌, ◌≤◌, …
…
```

- AnTT のファイルは、`ℕ` や `≡` さえも自動では取り込みません。そのため、よく使う名前をまとめて取り込む定型文を貼っています（Rattle のスキル説明にあるもの）。使わない名前があっても問題ありません。
- `◌≡◌` は演算子 `≡` の名前です（`◌` が引数の位置）。
- 最初の2行は、証明のファイルに付ける決まり文句です。
- `Rattle.forward.crate.needs` は、コンパイラが crate `forward` について作った「答えるべきゴールの型」の置き場所です。`given` は、不変条件など「埋めるべき欄」の置き場所です。

---

## 7. `rev`: コードを変えたら、不変条件を書き直す

[`rev/src/main.rt` 18〜31 行目](https://github.com/wurly200a/rattle-demos/blob/main/rev/src/main.rt#L18-L31):

```rust
fn find(items: &[u32], key: u32) -> Option<usize>
    ensures hit { (i : ℕ) → result ≡ Some i → item_at items.now i ≡ Some key }
    ensures miss { result ≡ None → (i : ℕ) → item_at items.now i ≢ Some key }
{
    // Rewritten: search from the end. The contract above is unchanged.
    let mut i = items.len();
    while i > 0 {
        i -= 1;
        if items[i] == key {
            return Some(i);
        }
    }
    None
}
```

**約束は1文字も変えていません。** 変えたのはコードだけです。

### 7.1 不変条件も逆向きになる

探す向きが逆になったので、「調べ終わった範囲」も逆になります。

**forward**（i = 3 の時点。i より前が調べ済み）

```mermaid
flowchart LR
    F0["0 済"] --- F1["1 済"] --- F2["2 済"] --- F3["3 ← i"] --- F4["4"] --- F5["5"]
    style F0 fill:#e0e0e0,stroke:#9e9e9e
    style F1 fill:#e0e0e0,stroke:#9e9e9e
    style F2 fill:#e0e0e0,stroke:#9e9e9e
```

**rev**（i = 3 の時点。i 以降が調べ済み）

```mermaid
flowchart LR
    R0["0"] --- R1["1"] --- R2["2"] --- R3["3 ← i 済"] --- R4["4 済"] --- R5["5 済"]
    style R3 fill:#e0e0e0,stroke:#9e9e9e
    style R4 fill:#e0e0e0,stroke:#9e9e9e
    style R5 fill:#e0e0e0,stroke:#9e9e9e
```

[`rev/proofs/Invariants.antt` 19〜27 行目](https://github.com/wurly200a/rattle-demos/blob/main/rev/proofs/Invariants.antt#L19-L27):

```antt
-- Everything at or after i has been checked and isn't key; i stays within the list,
-- and i itself moves toward 0.
abbrev pub find {𝓁} : find-given {𝓁, _}
find = record {
  loop-i = λ now.
    (now.i ≤ length now.items.now)
    × ((j : ℕ) → now.i ≤ j → get_elem? now.items.now j ≢ Some now.key);
  loop-i-measure = λ now. now.i;
}
```

| | forward | rev |
|---|---|---|
| 不変条件 | `j < i` の位置に key はない | `i ≤ j` の位置に key はない ＋ `i ≤ 長さ` |
| 尺度 | `長さ - i`（i が増える） | `i`（i が減る） |

`i ≤ 長さ` を足したのは、`i -= 1` のあとの `items[i]` が範囲内であることを示すためです。ループの中では `i > 0` なので、`i - 1 < 長さ` になります。

### 7.2 要らなくなった証明と、増えた証明

```mermaid
flowchart LR
    subgraph FW["forward で手で書いた証明"]
        M["miss<br/>（ループを抜けた → 全部調べた）"]
    end
    subgraph RV["rev で手で書いた証明"]
        IN["loop-i-init<br/>（ループに入る時点で不変条件が成り立つ）"]
    end
    M -- "rev では不要<br/>抜けるとき i = 0 で、不変条件が<br/>「0 以上のどこにも key はない」と言っている" --> X1(["自動で通る"])
    IN -- "forward では不要<br/>i = 0 なら「0 より前」は空" --> X2(["自動で通る"])
```

増えた証明は [`rev/proofs/Lib.antt` 24〜30 行目](https://github.com/wurly200a/rattle-demos/blob/main/rev/proofs/Lib.antt#L24-L30) です。

```antt
-- On entry i = length items: i ≤ length, and no position at or after the length holds anything,
-- since at_bound says that a position that holds a value is below the length.
pub find-loop-i-init {𝓁} : find-loop-i-init-goal {𝓁}
find-loop-i-init known =
  let is_length = known.len-i.ensures.value in
  (grind is_length,
   λ j at_or_after found. omega (is_length, at_or_after, at_bound known.args.items.now j found))
```

| 部分 | 意味 |
|---|---|
| `let 名前 = 値 in 式` | 名前を付けてから使う（Rust の `let`） |
| `known.len-i.ensures.value` | `items.len()` の約束から分かる事実「i の初期値 = 長さ」 |
| `( A, B )` | 「A かつ B」（`×`）の証明は、2つの証明の組 |
| `grind is_length` | 前半: `i ≤ 長さ`。i = 長さなので成り立つ |
| `λ j at_or_after found. …` | 後半: 「どんな j でも、i ≤ j なら j に key はない」。j と、`i ≤ j` の仮定と、「j に key がある」仮定を受け取って矛盾を導く |
| `at_bound list j found` | 標準の補題。「j 番目に値があるなら `j < 長さ`」 |
| `omega (…)` | 整数の不等式を自動で解く。`j < 長さ`、`長さ ≤ j`（`i = 長さ ≤ j`）は両立しないので矛盾 |

```mermaid
flowchart TD
    G["示したいこと: i = 長さ のとき、i ≤ j の位置 j に key はない"]
    G --> F["仮定 found: j に key がある"]
    F --> AB["at_bound: 値があるなら j ＜ 長さ"]
    G --> L["仮定: 長さ = i ≤ j"]
    AB --> O{"omega"}
    L --> O
    O --> X(["j ＜ 長さ と 長さ ≤ j は両立しない → 矛盾 ✔"])
```

範囲内（`items[i]`）、`i -= 1` のアンダーフロー、ループが終わることは、すべて自動で証明されました。

### 7.3 結果は変わったのに、約束は守っている

```mermaid
flowchart LR
    A0["0: 3"] --- A1["1: 1<br/>← forward が返す"] --- A2["2: 4"] --- A3["3: 1<br/>← rev が返す"] --- A4["4: 5"] --- A5["…"]
    style A1 fill:#c8f7c5,stroke:#2e7d32
    style A3 fill:#ffe0b2,stroke:#ef6c00
```

`1` を探すと、forward は位置 1、rev は位置 3 を返します。約束の `hit` は「返した位置には key がある」としか言っていないので、**どちらも約束どおり**です。

---

## 8. `first`: 約束を強めても、証明は増えなかった

[`first/src/main.rt` 15〜22 行目](https://github.com/wurly200a/rattle-demos/blob/main/first/src/main.rt#L15-L22):

```rust
/// New promise (`first`): the position is the first one that holds `key`.
#[total]
fn find(items: &[u32], key: u32) -> Option<usize>
    ensures hit { (i : ℕ) → result ≡ Some i → item_at items.now i ≡ Some key }
    ensures first { (i : ℕ) → result ≡ Some i → (j : ℕ) → j < i → item_at items.now j ≢ Some key }
    ensures miss { result ≡ None → (i : ℕ) → item_at items.now i ≢ Some key }
```

`first` は「結果が位置 i なら、i より前のどの位置 j にも key はない」、つまり**最初に見つかった位置を返す**という約束です。

コードも、[`proofs/`](https://github.com/wurly200a/rattle-demos/tree/main/first/proofs) も forward と同じです（crate 名が違うだけ）。**証明を1行も足さずに通りました。**

```mermaid
flowchart LR
    INV["forward の不変条件<br/>j ＜ i の位置に key はない"]
    FIRST["first の約束<br/>j ＜ i の位置に key はない<br/>（返す位置 i について）"]
    INV -- "return Some(i) の時点で<br/>そのまま使える" --> FIRST
```

forward の不変条件が言っていることが、そのまま `first` の中身だったからです。前から探すコードは、はじめから「最初の位置」を返す作りになっていた、ということが証明で裏付けられました。

---

## 9. `rev` に `first` を足すと、コンパイルできない

後ろから探す `rev` に、`first` の約束を足してみます。

```text
error: `find` has goals that its tactic doesn't prove
  --> rev/src/main.rt:18:1
    goal returns-then-items-key-clause-first, line 28 :
      ⟦(i : ℕ) → result ≡ Some i → (j : ℕ) → j < i → item_at items.now j ≢ Some key⟧
```

コンパイラは、「28 行目の `return` で、`first` の約束を守れることを証明できない」と言っています。実際に守れない入力があります。

```mermaid
flowchart LR
    B0["0: 1<br/>ここにも 1 がある"] --- B1["1: 1<br/>← rev が返す"]
    style B1 fill:#ffe0b2,stroke:#ef6c00
    style B0 fill:#ffcdd2,stroke:#c62828
```

`[1, 1]` から `1` を探すと、rev は位置 1 を返しますが、それより前の位置 0 にも `1` があります。

### 約束の強さ = 実装に許す自由の幅

```mermaid
flowchart TB
    subgraph W["約束: hit + miss（弱い）"]
        direction LR
        FW1["forward ✔"]
        RV1["rev ✔"]
    end
    subgraph S["約束: hit + first + miss（強い）"]
        direction LR
        FW2["forward ✔"]
        RV2["rev ✘"]
    end
    W -- "first を足す" --> S
```

| | 約束 | 通る実装 |
|---|---|---|
| 弱い | `hit` + `miss` | 前から探す・後ろから探す、どちらも |
| 強い | `hit` + `first` + `miss` | 前から探すものだけ |

---

## 10. 全体のまとめ

```mermaid
flowchart TB
    START(["forward<br/>コード・約束・証明が揃った状態"])
    START --> Q{"何を変える？"}
    Q -- "コード（リファクタリング）" --> C1["約束はそのまま"]
    C1 --> C2{"新しいコードは約束を守る？"}
    C2 -- "守る（rev）" --> C3["不変条件を書き直す<br/>→ ほとんど自動で通る ✔"]
    C2 -- "守らない（バグ）" --> C4["コンパイルエラー ✘<br/>証明では直せない"]
    Q -- "約束（強める）" --> P1["コードはそのまま"]
    P1 --> P2{"今のコードは新しい約束を守る？"}
    P2 -- "守る（first）" --> P3["必要な証明を足す<br/>（今回は不要だった）✔"]
    P2 -- "守らない（rev + first）" --> P4["コンパイルエラー ✘"]
```

- Rattle では、**約束が仕様**で、コードと証明がそれに合わせて動きます。
- コードを変えたときに書き直すのは、ほとんどが**ループ不変条件**です。不変条件はループの考え方そのものなので、アルゴリズムを変えれば不変条件も変わります。
- **約束を守れないコードは、証明をどう書いてもコンパイルできません。** バグはコンパイルの時点で止まります。
- 約束の強さは、実装に許す自由の幅です。弱すぎる約束は、意図しない実装も通してしまいます。わざとバグを入れて拒否されるか試すのが、約束の強さを確かめるよい方法です（[デモの解説](demos.md) の「試せるわざとのバグ」）。
