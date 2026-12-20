# ビルドしたコンパイラの使い方

## 1. 別のマシンに持っていく

ビルドしたコンパイラ `rattle/build/rattle` は、静的リンク（static-pie）の実行ファイルです。OS のライブラリに依存しないので、条件を満たす別の Linux マシンにそのまま持っていけます。

### 持っていく先の条件

- x86-64 Linux で、**AVX2 に対応した CPU**（`grep -c avx2 /proc/cpuinfo` が 0 以外）
  - Intel は第 4 世代（Haswell）以降、AMD は Zen 以降。WSL2 でも動く可能性は高いが未確認。
- メモリ 16GB 程度、ディスク 10GB 程度
- ネットワーク接続（初回に Bazel が依存物をダウンロードする）
- gcc と Bazelisk（下の 2 章）

rustup と 32GB のメモリが必要なのは、コンパイラ自体をビルドするときだけです。

### 持っていき方

`build/rattle` だけでは使えません。**同じコミットのリポジトリと一緒に**持っていきます。

- Bazel のルール、標準ライブラリ（`library/`）、証明用のロジック（`logic/`）を、コンパイラと組で使う前提になっています。
- コンパイラには自分のソースのハッシュが埋め込まれています。別のコミットのソースと混ぜると、合わなくなるおそれがあります。

例えば、リポジトリを `git archive` で固め、そこに `build/rattle` を足してアーカイブにします。

```sh
cd /path/to/rattle-repo          # rattle/ の隣に antt/ と x86-model/ があるフォルダ
name=rattle-$(git rev-parse --short HEAD)-x86_64-linux
git archive --format=tar --prefix=$name/ HEAD > $name.tar
tar --append -f $name.tar --transform "s|^rattle/build/rattle\$|$name/rattle/build/rattle|" rattle/build/rattle
zstd -19 -T0 $name.tar           # → $name.tar.zst（今回は 122MB）
sha256sum $name.tar.zst > $name.tar.zst.sha256
```

展開したら、まずハッシュと動作を確かめます。

```sh
sha256sum -c rattle-*.tar.zst.sha256
tar --zstd -xf rattle-*.tar.zst
cd rattle-*/rattle
build/rattle --help | head -3
```

### 注意

- **フォルダ構成を変えないでください。** `rattle/` の隣に `antt/` と `x86-model/` が必要です。
  - `rattle/antt/lib` は `../../antt/lib` へのシンボリックリンクです。
  - x86 のモデルは、`rattle/` の隣の `x86-model/` を読みます。別の場所に置くなら、環境変数 `X86_MODEL` に絶対パスを指定します。
- ソースを変更したら、`./bootstrap.sh build/rattle` で作り直します（約 45 分、rustup が必要）。

## 2. Bazelisk を入れる

Rattle のリポジトリの `.bazelversion` は Bazel **9.3.1** を指定しています。Bazelisk を使えば、このバージョンが自動で入ります。

```sh
# Go が入っている場合
go install github.com/bazelbuild/bazelisk@latest
ln -sf ~/go/bin/bazelisk ~/go/bin/bazel     # ~/go/bin を PATH に入れておく

# Go がない場合: https://github.com/bazelbuild/bazelisk/releases から
#   bazelisk-linux-amd64 をダウンロードし、bazel という名前で PATH に置く
bazel --version   # → bazel 9.3.1
```

## 3. 付属のサンプルを動かす: cat

標準入力をそのまま標準出力にコピーするプログラムです。

```sh
cd rattle
echo hello | bazel run //tests/programs/cat
# … Build completed successfully … の後に
# hello
```

- ソースは `tests/programs/cat/src/main.rt` です。仕様は `specs/Lib.antt`、証明は `proofs/*.antt` にあります。
  - 「入力をすべて出力にコピーする」ことが、入出力の契約（`requires` / `always` / `ensures`）として書かれています。
  - `#![never_panics]` で「panic しない」ことも証明しています。
- **初回は約 4 分 20 秒**かかりました。標準ライブラリ（core、heap、alloc、std）の証明チェックが走るためです。2 回目以降はキャッシュが効きます。
- メモリ 16GB のマシンでは `antt: memory is short, so some of the 12 jobs wait at times` と表示されます。antt が自分で並列数を調整しているだけで、エラーではありません。
- できた実行ファイルは `bazel-bin/tests/programs/cat/cat` です。

ほかのサンプル:

- `tests/first_programs/`: bank、game_of_life など入門向け
- `tests/programs/`: 機能ごとの例
- `examples/`: exprc など

## 4. よく使うコマンド

| やりたいこと | コマンド |
|---|---|
| 証明付きでビルド | `bazel build //PACKAGE:NAME` |
| ビルドして実行 | `bazel run //PACKAGE:NAME` |
| 変更分だけ証明を確認（速い） | `bazel run //PACKAGE:NAME.dev`。関数を絞るなら `-- --only PREFIX` |
| crate の `#[test]` を実行 | `bazel test //tests/runner/stack:stack_test` など |
| 証明なしでビルド（保証なし） | Rattle の README の "Building without proofs" を参照 |

## 5. 自分の Bazel モジュールから使う

Rattle のリポジトリの外でコードを書くときは、`tests/outside` をまねて、`MODULE.bazel` に次のように書きます。[rattle-demos](https://github.com/wurly200a/rattle-demos) もこの形です。

```python
bazel_dep(name = "rattle")
local_path_override(
    module_name = "rattle",
    path = "../rattle/rattle",   # Rattle のリポジトリの rattle/ フォルダ
)
```

`.bazelversion`（`9.3.1`）もコピーしておきます。モジュールが変わると、初回に標準ライブラリの証明チェックがもう一度走ります（約 3〜5 分）。

### いちばん単純な hello

`BUILD.bazel`:

```python
load("@rattle//bazel:rules.bzl", "rattle_binary")

rattle_binary(
    name = "hello",
    deps = ["@rattle//library/std"],
)
```

`src/main.rt`:

```rust
//! Prints a greeting. `println!` may do any IO, so `main` is unconfined and promises nothing.

#[unconfined]
fn main() {
    println!("hello, Rattle!");
}
```

```sh
bazel run //:hello
# hello, Rattle!
```

`println!` のように自由に入出力する関数には `#[unconfined]` が必要で、付けた `main` は動作について何も約束できません。これだけだと普通の Rust とほとんど変わらないので、Rattle らしさは [1. max: Rattle の基本](max.md) から見てください。
