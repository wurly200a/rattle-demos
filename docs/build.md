# Rattle コンパイラのビルド記録（メモリ 16GB での実施）

- 日付: 2026-12-19
- ソース: コミット `3237c1496bb7566637d2bacf51c67d8c984d4e56`（リポジトリの Initial release）
- 結果: `rattle/build/rattle` の生成に成功（約 112MB、static-pie、Stage 4 と Stage 5 がバイト単位で一致）
  - SHA-256: `f33002fbf311d44a0c1d4df229dbcbed5bdb06e401a992fb12f615fdc35747e0`

## 1. 実施環境

| 項目 | 内容 |
|---|---|
| CPU | Core i7-10700F（8 コア 16 スレッド） |
| メモリ | 16GB（DDR4-3200）＋ スワップファイル 16GB（ビルドの途中で追加） |
| OS | Ubuntu 26.04.1 LTS |
| ディスク | 空き 148GB（ビルド後の `rattle/build` は約 7.8GB） |
| ツール | rustup（`nightly-2026-08-15` は antt の `rust-toolchain.toml` から自動で入る）、gcc |

README の要求は「12 コア、32GB で 4〜6 時間」。

## 2. 16GB に収めるためにやったこと

リポジトリのファイルは一切変更せず、`bootstrap.sh` の外から次の3点を加えました。
スクリプトはリポジトリの [`tools/lowmem/`](https://github.com/wurly200a/rattle-demos/tree/main/tools/lowmem) にあります（使い方は 6 章）。

### 2.1 コンパイラの同時実行数を絞る（`RUN_UNDER` を利用）

`bootstrap/steps.sh` を読むと、メモリを多く使うのは次の2か所でした。

- `compile()`（Stage 2 以降）: crate ごとに object の生成をバックグラウンドで起動し、**終わりを待たずに次の crate へ進む**。そのため同時に動く数に上限がない。
- `optimize()`（Stage 3〜5）: `$(nproc)` 個、つまりこのマシンでは **16 個を並列**に動かす。

`steps.sh` には「各コンパイラは `$RUN_UNDER` を前に付けて起動する」という差し込み口があります。そこで、
ラッパー `run-limited.sh` を `RUN_UNDER` に指定しました。

- `flock` を使ったスロット（既定で 4 つ）を1つ取れたときだけコンパイラを起動する。
- 2 つ目以降のスロットは、`/proc/meminfo` の MemAvailable が約 6GB 以上のときだけ取る。
- 終了コードはそのまま返す。

object の生成はほかの処理を待たないので、スロットを待たせてもデッドロックしないことを確認したうえで使いました。

### 2.2 Stage 1（antt）の並列数を `JOBS=2` に

`compile_with_antt` は空きメモリ ÷ 4.3GB で並列数を決めます（このマシンでは 2）。それを明示的に `JOBS=2` にしました。
antt 側にも、失敗した処理を「並列数を半分、メモリ上限を 2 倍」にしてやり直す仕組みがあります（`bootstrap/modules.sh` の `each`）。

### 2.3 GNU coreutils に差し替え

Ubuntu 26.04 では `ls`、`sha256sum`、`install` などが **uutils（Rust 製）** になっていました。README は GNU coreutils 8.31 以上を求めています。
`gnu-coreutils` パッケージの `/usr/bin/gnuls` などを、`ls` などの元の名前でシンボリックリンクしたフォルダを作り、PATH の先頭に置きました。
find、grep、sed、xargs、tar はもともと GNU 版でした。awk は mawk ですが、問題は起きませんでした。

### 2.4 スワップ 16GB（保険）

```sh
sudo fallocate -l 16G /swapfile && sudo chmod 600 /swapfile && sudo mkswap /swapfile && sudo swapon /swapfile
```

再起動後も使う場合は `/etc/fstab` に `/swapfile none swap sw 0 0` を追加します。

### 2.5 実測したメモリ

- MemAvailable は最後まで 8〜11GB ほどあり、**スワップの使用は最大でも約 51MB** でした。
- メモリ不足で失敗してやり直した処理は 0 件です（`bootstrap.work/errors` は空）。
- 大きかったプロセス:
  - Stage 1 の antt: 1 プロセスあたり 0.4〜1.4GB（上限 4GiB）
  - Stage 2 の Cargo ビルド（image、LTO 付き）の rustc: 約 4.7GB
- **結論:** 並列数を絞れば、このマシンでは 16GB で足りました。スワップはほとんど使われていません。

## 3. 各 Stage の意味と所要時間

Rattle のコンパイラは Rattle 自身で書かれています（セルフホスト）。そのため、まず別の道具でコンパイラを作り、そのコンパイラで自分自身を作り直す、という段階を踏みます。

| Stage | 作る側 | できるもの | 実時間 |
|---|---|---|---|
| 0 | Cargo（Rust） | antt（証明支援系 AnTT の処理系） | 数分 |
| 1 | antt | 証明器を含まない、遅い最初のコンパイラ | 約 3 時間 40 分（〜17:40） |
| 2 | Stage 1 | 証明器を含むコンパイラ全体 | 約 30 分（17:42〜18:14） |
| 3 | Stage 2 | 開発用ビルド（O3 最適化を現実的な時間で回せる速さにするため） | 約 9 分（〜18:23） |
| 4 | Stage 3 | O3 最適化した完成品 | 約 4 分（〜18:27） |
| 5 | Stage 4 | もう一度同じものを作り、Stage 4 とバイト単位で一致するか確認 | 約 3 分（〜18:30） |

合計は約 4 時間 30 分で、README の目安（4〜6 時間）とほぼ同じでした。

### Stage 1 の中身（いちばん時間がかかる）

AnTT で書かれた小さな Rattle コンパイラを、antt の評価器の上で動かします（`reference/stage0/stage0.sh`）。

1. **syntax / names**: 構文解析と、crate ごとの名前解決。
2. **MIR**: 中間表現への変換。2679 バッチあり、約 1 時間 45 分かかった。後半のバッチほど重い。
3. **survey**（`bootstrap/assemble.sh`）: 実行ファイルに含める関数などを、`main` から呼ばれる順にたどって集める。見つかった要素の数は 783 → … → 4949 → … → 3 と減っていき、新しく見つかるものがなくなったところで終わる。
4. **code**: 実行コードを 418 ピースに分けて生成する。
5. **検証**: できたコードを antt でチェックする（`Target.antt`、`Compiled.antt`）。

Stage 1 のバックエンドには、「MIR の意味どおりの機械語を出す」ことの証明があり、antt がそれを直接チェックします。
証明支援系の中でコンパイラを動かすので遅いですが、その代わり、信頼しなければならないものが少なく済みます。

途中で `11 functions aren't compiled` や `not compiled: core::num::floats::_::floor` などと表示されますが、README にあるとおり問題のない注意書きです（浮動小数点の丸め関数など、Stage 1 では使わないもの）。

### Stage 5 で一致を確かめる意味

- コンパイラが自分自身をコンパイルし直しても、もう結果が変わらない状態（不動点）になっていることを確かめる。
- 同じソースからは必ず同じバイナリができる（再現性がある）ことを確かめる。

## 4. 考察

- **32GB が必要とされていた主な理由は、並列数の多さ**だと考えられます。1 プロセスあたりのメモリは最大でも 5GB 弱で、同時に動く数を絞れば 16GB でも足ります。今回は Stage 2〜5 のコンパイラも 4 本までに絞りました。
- **一番時間がかかるのは Stage 1**（全体の約 8 割）です。ここは `JOBS=2` で、load average は約 2.3 でした。16 スレッドの CPU はかなり余っていて、antt 1 プロセスあたり 1.4GB 程度だったので、**`JOBS=4〜6` にすればもっと速くなった可能性が高い**です。
- Stage 2〜5 は予想より速く、合わせて 50 分ほどで終わりました。並列数を絞った影響は小さかったと考えられます。
- 完成した `rattle` 自体は検証済みではありません（`bootstrap/README.md` の「What is trusted」より）。antt（Rust 製）を静的リンクしていることと、`bootstrap.sh` が証明をチェックせずにビルドすることが理由です。信頼の基盤は、antt と Rust ツールチェイン、参照用のフロントエンド、MIR と x86・Linux のモデル、ビルド用のシェルスクリプトです。
- **2 回目以降**は `./bootstrap.sh build/rattle` で、今ある `build/rattle` を使って Stage 1 を作れます（約 45 分）。遅い antt の段階を飛ばせます。

## 5. つまずいた点と注意

- **`bootstrap.sh` は起動するたびに `build/stage1〜5` を消します**。途中で止めると、最初からやり直しになります（Cargo のビルドキャッシュは残ります）。
- 最初に `setsid nohup` で起動したとき、記録した PID が外側のラッパーのものだったため、止めるときに子プロセスが残ってしまいました。止めるときは `pgrep -af 'bootstrap.sh|cargo|rustc|antt'` で残りがないか確認します。
- ビルドは別の端末でフォアグラウンドで実行し、`tee` でログも取りました。その端末を閉じるとビルドも止まるので注意します。

## 6. 再現手順（別のマシンで同じことをする場合）

```sh
# 前提: rustup、gcc、GNU coreutils（なければ gnu-coreutils パッケージ）
# Rattle のリポジトリ（rattle/ の隣に antt/ と x86-model/ がある形）を用意する
tools/lowmem/build-lowmem.sh /path/to/repo/rattle 2>&1 | tee build.log
# 調整したい場合の例: JOBS=4 SLOTS=4 tools/lowmem/build-lowmem.sh ...
```
