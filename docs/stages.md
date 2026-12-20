# ブートストラップの Stage 0〜5 は、なぜ必要なのか

[ビルド記録](build.md) では「何をしたか」を記録しました。このファイルでは「なぜその段階が要るのか」を説明します。
根拠は、リポジトリの `rattle/bootstrap.sh` 冒頭のコメント、`rattle/bootstrap/README.md`、`rattle/bootstrap/steps.sh` です。

## 0. 出発点にある問題: 「鶏が先か卵が先か」

Rattle のコンパイラは **Rattle で書かれています**（セルフホスト）。Rattle のソースをコンパイルするには Rattle のコンパイラが要りますが、最初はそれがありません。

よくある解決策は「前のバージョンのビルド済みバイナリを配布して、それを使う」ことです（rustc などがこの方式）。
しかし Rattle は「証明で正しさを保証する」ことが目的なので、**正体のわからないバイナリから始めることは避けたい**のです。
そこで Rattle は、**Rust で書かれた証明支援系 AnTT（antt）だけを土台にして、ソースから全部を組み上げる**方式をとっています。

> "The Rattle compiler is written in Rattle, so something else has to compile it first. We use AnTT for this, which means that you can build the whole toolchain from source without a prebuilt Rattle binary." — `bootstrap/README.md`

## 全体像

```mermaid
flowchart LR
    RS["Rust ツールチェイン<br/>(Cargo)"] -->|Stage 0| A["antt<br/>証明支援系"]
    A -->|"Stage 1<br/>antt の中で AnTT 製の<br/>小さなコンパイラを実行"| S1["stage1/bootstrap<br/>証明器なし・とても遅い"]
    S1 -->|"Stage 2<br/>最適化なし (--baseline)"| S2["stage2/rattle<br/>証明器あり・遅い"]
    S2 -->|"Stage 3<br/>dev ビルド"| S3["stage3/rattle<br/>そこそこ速い"]
    S3 -->|"Stage 4<br/>O3 + profile"| S4["stage4/rattle<br/>完成品"]
    S4 -->|"Stage 5<br/>O3 + profile"| S5["stage5/rattle"]
    S4 -.->|"バイト単位で比較"| CMP{"一致?"}
    S5 -.-> CMP
    CMP -->|yes| OUT["build/rattle"]
```

それぞれの Stage では、**ソースはいつも同じ Rattle コンパイラのソース**です。変わるのは「誰がコンパイルするか」と「どの程度最適化するか」だけです。

| Stage | 作る側 | ソース | 最適化 | できるもの | 一言でいうと |
|---|---|---|---|---|---|
| 0 | Cargo | antt（Rust） | release + LTO | `antt` | 土台を作る |
| 1 | antt | 証明器を除いたコンパイラ（`compiler/cli/bootstrap`） | なし | `stage1/bootstrap` | 最初の1本を作る |
| 2 | Stage 1 | コンパイラ全体（`compiler/cli/rattle`） | なし（`--baseline`） | `stage2/rattle` | 機能をそろえる |
| 3 | Stage 2 | 同上 | dev（crate をまたいだインライン化など） | `stage3/rattle` | 速くする（準備） |
| 4 | Stage 3 | 同上 | O3 ＋ 同梱の profile | `stage4/rattle` | 完成品を作る |
| 5 | Stage 4 | 同上 | O3 ＋ 同梱の profile | `stage5/rattle` | 完成品を検証する |

---

## Stage 0: antt を作る

**やること:** Cargo で `antt` を release ビルドする（musl 向け、LTO 付き）。

**なぜ必要か**
- 「Rattle 以外の、すでに信頼できる道具」から始めるための土台です。Rust ツールチェインと antt は、`bootstrap/README.md` の「What is trusted」（信頼しなければならないもの）に挙がっています。
- antt には2つの役割があります。
  1. **証明をチェックする**: 正しさを確かめる役。
  2. **AnTT のプログラムを評価（実行）する**: 計算をする役。
- Stage 1 ではこの 2 つ目の役割を使い、antt を「AnTT で書かれたコンパイラを動かす計算機」として使います。
- musl 向けの静的リンクにしているので、どの Linux でも同じように動きます。完成品の `rattle` も antt を静的リンクしています（Stage 2 以降の `image`）。

## Stage 1: antt の中で、最初のコンパイラを作る

**やること:** `reference/stage0/stage0.sh` で、AnTT で書かれた小さな Rattle コンパイラを antt に実行させ、コンパイラ（証明器を除いた版）をコンパイルする。

```mermaid
flowchart TB
    subgraph antt["antt の評価器の上で動く (AnTT 製)"]
        FE["参照用フロントエンド<br/>reference/<br/>ソース → MIR"] --> BE["小さなバックエンド<br/>bootstrap/backend/<br/>MIR → x86 機械語"]
    end
    SRC["Rattle コンパイラのソース<br/>証明器なし構成"] --> FE
    BE --> BIN["stage1/bootstrap"]
    TH["バックエンドの正しさの定理<br/>bootstrap/proof"] -. "antt が直接チェック" .-> BE
```

**なぜ必要か**
- **卵を最初に1つ作る段階**です。Rattle のバイナリがまだ1つもない状態から、最初の1本を作れるのはここだけです。
- **なぜ antt の中で動かすのか:** バックエンド（MIR を機械語にする部分）には、「MIR の意味どおりの機械語を出す」という定理の証明があり、antt がそれを直接チェックします（`bootstrap/proof`、`Compiled.antt`）。
  - 証明支援系の中でコンパイラを動かすので、コード生成の部分を信じるのに、余計なバイナリを信じる必要がありません。
  - フロントエンド（参照用の実装）は検証されていないので、信頼の基盤に含まれます。
- **なぜ遅いのか:** 証明支援系の評価器は、普通の CPU 実行に比べてはるかに遅いからです。今回のビルドでも全体の約 8 割（約 3 時間 40 分）をここが占めました。
  - antt は評価中にメモリを解放しないので、作業を小さく分けて別々のプロセスで実行します（MIR 2679 バッチ、コード 418 ピースなど）。
- **なぜ証明器を除くのか:** 証明器（antt の Rust 製部分とつながる部分を含む）まで、この遅い方法でコンパイルするのは割に合いません。ここでは「Rattle のソースをコンパイルできる」最小限の構成（`compiler/cli/bootstrap`、`proves_on_build = False`）だけを作ります。
- **できるものの性質:** 小さなバックエンドが出すコードは最適化されていないので、`stage1/bootstrap` 自体も遅いコンパイラです。

## Stage 2: 機能のそろったコンパイラを作る

**やること:** `stage1/bootstrap` で、**証明器を含むコンパイラ全体**（`compiler/cli/rattle`）を、最適化なし（`--baseline`、「optimize nothing」）でコンパイルする。続けて、antt を Cargo で組み込み用（`image`）にビルドし、リンクする。

**なぜ必要か**
- Stage 1 のコンパイラには証明器がありません。**本物の Rattle コンパイラ（証明器つき）**を手に入れる最初の段階です。
- ここからは、Rattle 本来のバックエンド（Rattle で書かれ、Stage 1 で機械語になったもの）がコード生成を担当します。
- **なぜ最適化しないのか:** `stage1/bootstrap` 自体が遅いので、重い最適化をさせると時間がかかりすぎます。まずは正しく動くものを作ることを優先します。
- **できるものの性質:** 機能はそろっていますが、最適化なしのコードなので遅いです。

## Stage 3: 最適化をかけられる速さにする

**やること:** `stage2/rattle` で、コンパイラ全体をもう一度、dev 設定でコンパイルする。各 crate の関数本体（`bodies`）を書き出し、下の crate の関数をインライン化できる形で最適化する。

**なぜ必要か**
- `bootstrap.sh` のコメントに "It is fast enough to run O3"（O3 を回せる速さになる）とあるとおり、**次の O3 を現実的な時間で回すための足場**です。
- O3 は重い最適化です。遅い `stage2/rattle` で直接 O3 をかけるより、一度そこそこ速いコンパイラを作り、それに O3 をやらせたほうが、全体として速く終わります。
- 今回の実測では、Stage 3 は約 9 分、Stage 4 と 5 はそれぞれ約 3〜4 分でした。

## Stage 4: 完成品を作る

**やること:** `stage3/rattle` で、コンパイラ全体を **O3** で、同梱の profile（`compiler/cli/rattle/profile.txt`）を使ってコンパイルする。

**なぜ必要か**
- 実際に使う、**いちばん速いコンパイラ**を作る段階です。
- profile は、どの部分をよく通るかという情報で、最適化の判断に使います。普通は実行して計測しますが、ここでは**リポジトリに同梱された固定のもの**を使います。コメントの "nothing is measured" はこの意味です。
  - 計測しないので、誰がいつビルドしても、同じ判断で最適化されます。これは次の Stage 5 で、結果が一致することの前提になります。

## Stage 5: もう一度作って、一致するか確かめる

**やること:** `stage4/rattle` で、Stage 4 と**まったく同じ設定**でもう一度ビルドし、`diff --recursive` で Stage 4 の出力と比べる。1バイトでも違えばビルドは失敗します。

```mermaid
flowchart LR
    S3["stage3/rattle<br/>dev ビルドのコンパイラ"] -->|"O3 でコンパイル"| S4["stage4 の出力"]
    S4C["stage4/rattle<br/>O3 ビルドのコンパイラ"] -->|"O3 でコンパイル"| S5["stage5 の出力"]
    S4 --- EQ{"同じソース・同じ設定<br/>作ったコンパイラだけが違う"}
    S5 --- EQ
    EQ -->|"バイト単位で一致"| OK["OK: 不動点に到達、再現性あり"]
```

**なぜ必要か**
- Stage 4 と Stage 5 で違うのは、**コンパイルしているコンパイラ自身がどう作られたか**だけです。Stage 4 は dev ビルドのコンパイラ、Stage 5 は O3 ビルドのコンパイラが作っています。
- コンパイラが正しく、毎回同じ結果を出すなら、作られ方が違っても、**出力は同じソースだけで決まるはず**です。だから一致するはずです。
- 一致すれば、次の 3 点が確認できます。
  1. **不動点に達した:** コンパイラで自分自身を作り直しても、もう結果が変わらない。
  2. **再現性がある:** 同じソースからは必ず同じバイナリができる。乱数、時刻、計測した profile などは混ざっていない。
  3. **最適化の誤りを見つけやすい:** O3 の最適化にバグがあって stage4/rattle の動作がおかしければ、stage5 の出力が変わり、ここで気づける可能性が高い。
- 今回の結果は "Stages 4 and 5 are equal." でした。SHA-256 は `f33002fb…` です。

---

## 信頼の流れ（何を信じれば、最終的な rattle を信じられるか）

```mermaid
flowchart TB
    T1["信頼する: Rust ツールチェイン"] --> T2["信頼する: antt"]
    T2 --> P["antt が証明をチェック:<br/>Stage 1 のバックエンドは<br/>MIR の意味どおりの機械語を出す"]
    T3["信頼する: 参照用フロントエンド<br/>(検証されていない)"] --> S1["stage1/bootstrap"]
    P --> S1
    T4["信頼する: MIR の意味、<br/>x86・Linux のモデル"] --> P
    T5["信頼する: ビルド用シェルスクリプト"] --> S1
    S1 --> S2["stage2 → stage3 → stage4"]
    S2 --> CHK["Stage 5 で再現性を確認"]
    CHK --> R["build/rattle<br/>(rattle 自体は検証済みではない)"]
```

- 信頼の基盤（`bootstrap/README.md` の「What is trusted」）は、次のものです。
  - antt と、それを作る Rust ツールチェイン
  - 参照用のフロントエンド（検証されていない）
  - MIR の意味と、x86・Linux のモデル
  - ビルドを動かすシェルスクリプト
- 最終的な `rattle` 実行ファイル自体は**検証済みではありません**。antt（Rust 製）を静的リンクしていることと、`bootstrap.sh` が証明をチェックせずにビルドすることが理由です（ログの最後の "no theorem covers it" はこの意味です）。
- それでも、正体のわからないバイナリを使わずに、ソースと antt から作り上げているので、「誰かが用意したバイナリに何か仕込まれていないか」を心配する必要は小さくなります。
- さらに強い保証が欲しい場合は、`bootstrap/recheck` の仕組みがあります。条件はありますが、プログラムの証明を antt だけでチェックし直し、Stage 1 の検証済みバックエンドでコンパイルできます（`bootstrap/README.md` の「Rechecking proofs」）。

## 2 回目以降の近道: `./bootstrap.sh build/rattle`

すでにコンパイラ（今回の `build/rattle`）があれば、Stage 1 を「antt の中で動かす」代わりに、そのコンパイラに作らせることができます。

```mermaid
flowchart LR
    G["既存の build/rattle<br/>(信頼して使う)"] -->|"Stage 1"| S1["stage1/bootstrap"]
    S1 --> S2["Stage 2"] --> S3["Stage 3"] --> S4["Stage 4"] --> S5["Stage 5"]
```

- いちばん重い antt の段階を飛ばせるので、全体は約 45 分で終わります。
- その代わり、**渡したコンパイラを信頼する**ことになり、どの Stage にも定理の裏付けがなくなります。`bootstrap.sh` のコメント "That compiler is then trusted, and no stage has a theorem." はこの意味です。
- コンパイラのソースを書き換えたあとの再ビルドには、こちらを使います。

## まとめ

| Stage | ないと何が困るか |
|---|---|
| 0 | 土台がない。ビルド済みの Rattle バイナリに頼るしかなくなる |
| 1 | 最初の Rattle バイナリが作れない（鶏と卵の問題が解けない） |
| 2 | 証明器がない。Rattle の本来の目的（証明つきコンパイル）が果たせない |
| 3 | 遅いコンパイラで O3 をかけることになり、時間がかかりすぎる |
| 4 | 実用的な速さのコンパイラが手に入らない |
| 5 | 結果に再現性があるか、自分自身を正しくコンパイルできているかを確かめられない |
