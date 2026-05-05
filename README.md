# mjlab-tutorial

[mjlab](https://github.com/mujocolab/mjlab) を DGX Spark (Grace ARM + Blackwell) 上で動かすためのチュートリアル環境。Docker 化済みで、可視化は Sunshine + Moonlight (pixel streaming) と rerun (state streaming) を使い分けられる。

## 構成

- **コンテナ**: mjlab + rerun-sdk + uv ベースの Python 3.13 環境。CUDA 12.8 runtime。
- **可視化方式**:
  - **rerun**: 学習ログ・trajectory 可視化用。コンテナ内で起動 → ローカルブラウザで参照 (port 9090)。
  - **MuJoCo native viewer**: コンテナ内で起動 → ホスト X server に表示 → Sunshine でキャプチャ → Moonlight で受信。
- **GPU**: NVIDIA Container Toolkit 経由で Blackwell に直接アクセス。

## 前提

ホスト側 (DGX Spark) に以下が入っていること:

- Docker (29.x で確認)
- NVIDIA Container Toolkit (`nvidia-container-toolkit` 1.18+)
- NVIDIA driver (580.x+ / CUDA 13.0 driver で動作確認)
- Sunshine をホスト側に導入する場合は [`scripts/setup-sunshine.md`](scripts/setup-sunshine.md) を参照

## クイックスタート

```bash
# 1. ロックファイル生成 (初回のみ)
make lock

# 2. イメージビルド
make build

# 3. ヘッドレスで sanity check
make headless

# 4. mjlab demo (ヘッドレスで実行)
make demo

# 5. ネイティブ viewer で demo
xhost +local:docker          # 一度だけホストで実行
make demo-viewer

# 6. rerun web viewer 起動 (別端末: localhost:9090)
make rerun-serve
```

`make help` で全ターゲット一覧。

## 可視化フロー

### 学習中の可視化 (rerun)

```python
import rerun as rr
rr.init("mjlab-train", spawn=False)
rr.connect_grpc("rerun+http://0.0.0.0:9876")
# 以降 rr.log("path", ...) で送信
```

`make rerun-serve` でコンテナ内に gRPC 受け口 + Web viewer を立てる。ローカルマシンのブラウザで `http://<dgx-spark>:9090` を開けば 3D シーンとメトリクスが見える。

### インタラクティブな viewer (Sunshine 経由)

```bash
make demo-viewer  # コンテナ内で MuJoCo viewer をホスト X server に表示
```

ローカルの Moonlight クライアントで DGX Spark のデスクトップに接続すれば、コンテナ内の viewer ウィンドウがそのまま見え、マウスでカメラ操作・body の摘み・pause/step が可能。Sunshine セットアップは [`scripts/setup-sunshine.md`](scripts/setup-sunshine.md)。

## ファイル

| ファイル | 役割 |
|---|---|
| `Dockerfile` | mjlab + rerun の Docker イメージ |
| `compose.yaml` | GPU + X11 + ポート設定 |
| `pyproject.toml` | Python 依存 (uv 管理) |
| `Makefile` | 操作の薄いラッパー |
| `scripts/setup-sunshine.md` | ホスト側の Sunshine 構築手順 |

## TODO

- [ ] velocity tracking タスクの最小学習スクリプト
- [ ] rerun-sdk で MuJoCo シーンを log する例
- [ ] checkpoint replay スクリプト
- [ ] devcontainer.json (VS Code Remote-SSH 用)

## 参考

- [mjlab (GitHub)](https://github.com/mujocolab/mjlab)
- [mjlab Installation Guide](https://mujocolab.github.io/mjlab/main/source/installation.html)
- [Sunshine](https://github.com/LizardByte/Sunshine) / [Moonlight](https://moonlight-stream.org/)
- [rerun.io](https://rerun.io/)
