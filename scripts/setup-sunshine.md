# Sunshine + Moonlight on DGX Spark

DGX Spark (Grace ARM + Blackwell) のホスト側に Sunshine を立てて、ローカルマシンの Moonlight クライアントから接続するための手順。Docker コンテナはこの構成と独立で、コンテナ内の MuJoCo viewer はホストの X server に X11 socket 経由でレンダリングし、Sunshine がそれをキャプチャして NVENC で配信する。

## 前提

- DGX Spark に Xorg / Wayland セッションが稼働している (gnome-shell が起動していることは `nvidia-smi` で確認済み)
- ホストでデスクトップにログイン済み (Sunshine はそのデスクトップをキャプチャする)
- ローカルマシン (Mac / Win / Linux) に Moonlight 公式クライアントを導入

## サーバー (DGX Spark) 側

### 1. Sunshine 導入

ARM64 Linux 向けのリリース確認:

```bash
# 公式リリース (aarch64 deb)
ARCH=$(dpkg --print-architecture)
gh release view --repo LizardByte/Sunshine --json assets \
    --jq '.assets[] | select(.name | test("ubuntu.*'"$ARCH"'\\.deb$")).url'
```

aarch64 の deb があればダウンロードして:

```bash
sudo apt install ./sunshine-*.deb
```

無ければソースビルド (CUDA toolkit 必須):

```bash
sudo apt install -y cmake g++ libssl-dev libavdevice-dev libboost-all-dev \
    libpulse-dev libopus-dev libdrm-dev libcap-dev libcurl4-openssl-dev \
    libwayland-dev libx11-dev libxcb-shm0-dev libxcb-xfixes0-dev libxrandr-dev \
    libxtst-dev libxcb1-dev libnuma-dev libminiupnpc-dev nvidia-cuda-toolkit
git clone https://github.com/LizardByte/Sunshine.git --recurse-submodules
cd Sunshine && mkdir build && cd build
cmake -DCMAKE_BUILD_TYPE=Release ..
make -j$(nproc)
sudo make install
```

### 2. systemd service として起動

```bash
sunshine -0  # 初回起動: web UI のクレデンシャル生成
systemctl --user enable --now sunshine
```

ブラウザで `https://<dgx-spark>:47990` を開き、admin ユーザー作成。

### 3. ファイアウォール / SSH ポートフォワード

直接アクセス可能なら以下のポートを開放:

| ポート | 用途 |
|---|---|
| 47984 (TCP) | HTTPS (ペアリング) |
| 47989 (TCP) | HTTP (ペアリング) |
| 47990 (TCP) | Web UI |
| 48010 (TCP) | RTSP |
| 47998-48000 (UDP) | ビデオ/オーディオ/コントロール |

社内ネットワーク経由などで直アクセス不可の場合は SSH トンネル:

```bash
ssh -L 47990:localhost:47990 \
    -L 47989:localhost:47989 \
    -L 47984:localhost:47984 \
    -L 48010:localhost:48010 \
    <dgx-spark>
```

UDP は SSH では転送できないので、ストリーミング自体は VPN もしくは UDP 転送ツール (e.g. socat over wireguard) が必要。社内 LAN 内にいるなら直接続が前提。

### 4. NVENC 確認

```bash
ffmpeg -encoders 2>/dev/null | grep nvenc
# h264_nvenc / hevc_nvenc / av1_nvenc が出ればOK
```

Blackwell 世代は AV1 NVENC まで対応しているので、Moonlight 側で AV1 を選ぶと帯域が最も小さい。

## クライアント (ローカル) 側

[Moonlight](https://moonlight-stream.org/) を導入。`Add Host` で DGX Spark の IP を入力、Web UI で表示される PIN でペアリング。

ストリーミング設定:

- 解像度: ローカルディスプレイのネイティブ解像度に合わせる
- FPS: 60 (3D viz 用途なら十分)
- Bitrate: 20-50 Mbps (社内 LAN 想定)
- Codec: AV1 → HEVC → H.264 の順で試す

## Docker コンテナと併用するとき

このプロジェクトの Docker コンテナは `compose.yaml` で `/tmp/.X11-unix` をホストとバインドマウントしているので、ホストデスクトップにログインしてある状態であれば、コンテナ内から `make demo-viewer` で起動した MuJoCo viewer がホストの X server に表示される。Moonlight でホストデスクトップを覗いていればそのまま見える。

ホストのターミナルで一度だけ:

```bash
xhost +local:docker
```

を実行してコンテナからの X11 接続を許可する (再起動で消える)。
