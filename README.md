# SelectCopy

マウスで文字を選ぶだけで、その文字がクリップボードにコピーされる Mac のメニューバーアプリです。ブラウザ、エディタ、ターミナルなど、どのアプリで選んでも Cmd+C を押さずに貼り付けられます。

## インストール

Apple シリコンの Mac、macOS 13 以降で動きます。[Homebrew](https://brew.sh/ja/) で入れます。

```sh
brew install --cask watahiki606/tap/select-copy
```

「アプリケーション」フォルダに SelectCopy が入ります。初めて開いたときは、下の「初めて使うときの設定」で許可を出します。

[Releases](https://github.com/watahiki606/select-copy/releases) から zip を落として、中の SelectCopy を「アプリケーション」フォルダに移しても使えます。

## 使い方

1. SelectCopy を開くと、メニューバーにクリップボードのアイコンが出ます。メニューバーが混んでいるとアイコンは「«」の中にしまわれるので、「«」を押して探します。
2. 文字をドラッグして選びます。ダブルクリックやトリプルクリック、Shift を押しながらのクリックで選んでもかまいません。
3. 選んだ時点でコピーされています。貼り付けたい場所で Cmd+V を押します。

メニューバーのアイコンをクリックすると、次の項目があります。

- **選択したらコピー**: チェックを外すと、コピーを一時的に止めます。
- **ログイン時に起動**: チェックを入れると、Mac にログインしたとき自動で立ち上がります。
- **SelectCopy を終了**

次の場合はコピーしません。

- パスワード欄の文字を選んだとき。
- 何も選ばずにクリックしただけのとき。クリップボードの中身はそのまま残ります。
- パスワードの入力中など、Mac が入力を保護している間。このときはどのアプリで選んでもコピーしません。

## 初めて使うときの設定

SelectCopy がほかのアプリで選ばれた文字を読むには、Mac の設定で許可が要ります。

1. Spotlight か、Finder の「アプリケーション」フォルダから SelectCopy を開きます。
2. 許可を求める案内が出たら、「システム設定を開く」を押します。案内が出ないときは、メニューバーのアイコンから「アクセシビリティを許可する…」を選びます。
3. システム設定の「プライバシーとセキュリティ」の中に、ほかのアプリの操作を許可する一覧が開きます。英語表示の macOS 27 では「Device Control and Data Access」、以前の macOS では「アクセシビリティ」という名前です。一覧にある SelectCopy のスイッチをオンにします。Mac のログインパスワードか Touch ID を求められたら入力します。
4. 文字を選んでみて、コピーされれば完了です。されないときは、メニューから SelectCopy を終了し、もう一度開きます。

## ビルドとインストール

Xcode のコマンドラインツールが入った Mac で、次を実行します。

```sh
./build.sh          # build/SelectCopy.app を作る
./build.sh install  # 作ったうえで ~/Applications/SelectCopy.app に入れる
```

配布用の zip は、Developer ID で署名し、Apple の公証を通して作ります。`NOTARY_PROFILE` には `xcrun notarytool store-credentials` で保存したプロファイル名を渡します。

```sh
NOTARY_PROFILE=<プロファイル名> ./build.sh release  # build/SelectCopy-<版>.zip ができる
```

署名には、キーチェーンにある「Apple Development」の証明書を使います。別の証明書を使うときは `SIGN_ID="Developer ID Application" ./build.sh install` のように指定します。証明書がないときは簡易署名になり、作り直すたびにアクセシビリティの許可をやり直す必要があります。

## 仕組み

マウスの左ボタンを離したとき、前面のアプリでフォーカスのある部品から、アクセシビリティ API で選択中の文字を読みます。文字があれば、今のクリップボードと違うときだけ書き込みます。Cmd+C のキー操作は送りません。

- 選択文字は `kAXSelectedTextAttribute` で読みます。Safari の本文のようにこの属性を持たない部品では、WebKit が出している `AXSelectedTextMarkerRange` と `AXStringForTextMarkerRange` で読みます。
- Chrome は、支援技術から呼ばれるまで画面の部品を公開しません。フォーカスのある部品が取れないアプリには、一度だけ `AXEnhancedUserInterface` を設定して公開を促します。
- 部品の種類が `AXSecureTextField` のとき、または入力の保護 `IsSecureEventInputEnabled()` が有効なときは、パスワード欄とみなして読みません。
- 選択が起きうる操作だけを対象にします。4 ポイントより長いドラッグ、ダブルクリック以上、Shift を押したクリックです。ただのクリックでは何もしません。
- ログイン時の起動には `SMAppService.mainApp` を使います。

### 参考にした Apple のドキュメント

- [kAXSelectedTextAttribute](https://developer.apple.com/documentation/applicationservices/kaxselectedtextattribute)
- [kAXSecureTextFieldSubrole](https://developer.apple.com/documentation/applicationservices/kaxsecuretextfieldsubrole)
- [AXIsProcessTrustedWithOptions](https://developer.apple.com/documentation/applicationservices/1459186-axisprocesstrustedwithoptions)
- [AXUIElementCreateSystemWide](https://developer.apple.com/documentation/applicationservices/1462095-axuielementcreatesystemwide)
- [NSEvent.addGlobalMonitorForEvents(matching:handler:)](https://developer.apple.com/documentation/appkit/nsevent/addglobalmonitorforevents(matching:handler:))
- [CGEvent.post(tap:)](https://developer.apple.com/documentation/coregraphics/cgevent/post(tap:))
- [NSPasteboard.changeCount](https://developer.apple.com/documentation/appkit/nspasteboard/changecount)
- [SMAppService.mainApp](https://developer.apple.com/documentation/servicemanagement/smappservice/mainapp)
- [SMAppService.register()](https://developer.apple.com/documentation/servicemanagement/smappservice/register())
