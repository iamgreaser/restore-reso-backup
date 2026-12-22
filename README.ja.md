(`README.md`からローカルLLMに翻訳しました。間違ったらごめんなさい。)

# 警告！警告！警告！ResoniteAccountDownloader でバックアップを実行した際にダウンロードが途中で失敗した場合、アセットがあるべき位置に空のファイルが大量に生成されてしまいます。その後、バックアップの更新を試みると、これらのファイルはスキップされるので、壊れたバックアップになってしまいます！何かを削除し始める前に、確実にこれが起きていないかを確認してください！

近日中に、[ResoniteAccountDownloader](https://github.com/Yellow-Dog-Man/ResoniteAccountDownloader) のバックアップ Anything を resonitepackage に変換して、必要に応じて再インポートできるようにするツールが追加される予定です。

## 使い方

これはコマンドラインインターフェース（CLI）ツールです。ResoniteAccountDownloader バックアップのベースディレクトリを指定すると、インベントリ内のすべてのアイテムの一覧を取得できます。

ResoniteAccountDownloader のベースディレクトリには、少なくとも以下が含まれます：

- `Assets/`
- `U-your-user-id-goes-here/`

警告：これはインベントリからのアイテムの復元のみ可能です！ワールドはまだ復元できません！ワールドオーブはワールドではありません！

```
  rrb --help
  rrb
    この助けの見せる。
  rrb path/to/backup/dir/ list
    アカウントバックアップを読み込んでインベントリに全部を見せる。
  rrb path/to/backup/dir/ pack R-item-id output.resonitepackage
    インベントリから読み込んで*.resonitepackageに保存する。  Reads an item from your inventory, and saves it as a *.resonitepackage.
```

## ビルド

Zig 0.17.1 が必要です。以下から取得できるかもしれません：https://ziglang.org/download/

Git を使っている場合は、サブモジュールも取得することを忘れないでください！

以下を実行してください：

    zig build

すると `zig-out/bin/` に実行可能なことが生成されるはずです。Windows ではたぶん `zig-out/bin/rrb.exe`、Windows 以外では `zig-out/bin/rrb` です。

Makefile については心配しないでください。あれは独自の配布用パッケージを作るためのものです。Info-ZIP がインストールされた一般的な Linux 環境で実行すべきです。

## ライセンス

restore-reso-backup (rrb) のメインソースコードは Zero-Clause BSD (0BSD) ライセンスの下で公開されています。ただし、より制限の厳しいライセンスの下で公開されているソフトウェアに依存しています：

- libbrotli (MIT)
- Zig 0.17.1 `std` モジュール (MIT)

実際のライセンス本文については LICENCE.md を参照してください。

## AI の開示

翻訳には LLM が使われます。私は壊れた日本語を話す方法を知っており、手元に辞書ソフトウェアも持っています。

AI の支援を受けたコミットは受け入れられますが、コミた内容に対する責任はあなた自身にあります。それらは人間によって検証され、あまりに複雑なものは拒否する権利を私には留保 so please be considerate.
