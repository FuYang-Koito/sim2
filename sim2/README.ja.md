# sim2 — データ駆動のミラー運動シミュレーション

純 Python で再実装したミラー運動のクローズドループシミュレーション。制御系はファームウェア
`zu5ev_spad/vitis/real-time/src/motion_compute/`（loop.c、motion_compute.c、
plan.c のコンパイル時数学）からビット単位で移植し、物理モデルは
`sim/test_motion_compute.cpp` の plant モデルを移植したもの。実際の C ファームウェアを
リンクする `sim/` の参照シミュレーションと違い、ここでは **plan と物理パラメータを
すべてユーザー提供の YAML ファイルから読み込む**ため、どのパラメータを変えても
コンパイラは不要。

## 忠実度

`validate.py` は `../sim` の C++ 参照シミュレーション（実ファームウェアソースをリンク）を
ビルド・実行し、ファームウェアの全 6 profile をそれぞれ 4 秒走らせ、両者の軌跡ログが
印字精度（各行各列 %.9g）で**ビット単位に一致**することを要求する。これを実現している
のは：

- ファームウェア内の float 演算は、ここではすべて numpy float32 の逐次演算で再現
  （PD フィードバック、biquad 出力フィルタ、速度スケーリング）；
- double 演算は C と同じ式の結合順序を維持（plan 補間、plant 積分、
  plan.c のコンパイル時定数導出）；
- 2⁻³² 秒の固定小数点時間、`cycle_scale` の uint64 ラップアラウンド演算、各所の
  整数切り捨てを C のセマンティクス通りに逐一移植。

```
$ python3 validate.py
profile 1 (100deg_20fps                ): OK, 200000 rows bit-identical
...（6 profile すべて一致）
PASS: the Python port reproduces the firmware bit for bit
```

## 使い方

依存関係：Python 3.10+、numpy、pyyaml；グラフ出力には matplotlib。いずれも Ubuntu で
一般的なパッケージで、scipy は不要。

```bash
# シミュレーションを 1 回実行：plan + 物理パラメータ → 統計 + 軌跡 TSV（C 版と同一フォーマット）
python3 run_sim.py --plan configs/plan_100deg_20fps.yaml \
    --physical configs/physical_100deg.yaml

# 主なオプション
#   --duration 8      シミュレーション時間（0.5..30 s、デフォルト 4；統計は後半のみ対象）
#   --out DIR         出力ディレクトリ（デフォルト ./out）
#   --log PATH        TSV のパスを指定
#   --json            統計を JSON で出力（スクリプト / Web からの利用向け）
#   --plot            全体概要 + 定常状態拡大の PNG を 2 枚保存

# C ファームウェア参照とのビット単位照合（../sim をコンパイルできる環境、つまり gcc/g++ が必要）
python3 validate.py
```

4 秒のシミュレーションは約 2 秒で完了する。軌跡 TSV は `sim/` と同じフォーマットなので、
`sim/plot_motion.py` などの既存ツールをそのまま使い回せる。

## Web UI（ローカル・インタラクティブ）

```bash
python3 server.py              # 起動して http://127.0.0.1:8000/ を自動で開く
python3 server.py --port 9000 --no-open
```

- 左側でサンプルを選択、自分の plan / physical YAML をアップロード、またはテキスト
  ボックスで直接編集；右側に統計テーブルとインタラクティブなチャート（全体の位置
  エンベロープ、定常状態の位置/速度/電圧、マウスホバーで各点の値を表示）を出力し、
  軌跡 TSV のダウンロードも可能。
- **plan の確認**：軌跡テーブルのみ構築（エンドポイント、総時間、暗黙のフレームレート、
  開始位置）し、シミュレーションは実行しない。plan パラメータの素早い確認用。
- **シミュレーション実行**：完全なクローズドループシミュレーション。入力はブラウザの
  localStorage に保存され、リロードしても失われない。
- ページ右上の「パラメータと数式」（`/docs`）は独立したドキュメントページ：
  plan / physical YAML の全調整可能パラメータ、plant の物理式、コントローラの式を
  中国語/日本語/英語で切り替えて閲覧できる。
- 純標準ライブラリ実装で、127.0.0.1 のみ待ち受け、データは外部に出ない；ライト/ダーク
  テーマはシステムに追随；URL に `?autorun` を付けるとページを開いた後に現在の設定で
  自動的に 1 回実行する。

## 単体での持ち出し

sim2 は自己完結している：フォルダ全体をどこへコピーしても、CLI と Web UI はそのまま
動く（configs/、web/ はフォルダ内にあり、コードは自身からの相対パスしか使わず、実行時に
リポジトリの他のファイルを読まない）。`out/`、`build/`、`__pycache__/` は実行時の生成物
なのでコピー不要。

唯一の例外は `validate.py`：ビット単位照合には `../sim` の C++ 参照のコンパイル・実行が
必要で、そのために `zu5ev_spad/` ファームウェアソースと gcc が要る。リポジトリ外で
実行すると案内を表示して終了する；必要なら `--sim-dir` で完全な checkout の sim/
ディレクトリを指定する。

ビット単位の一致は Python 3.10 + numpy 2.2.6 で検証済み（float32 の再現は numpy の
スカラー昇格規則に依存する）；numpy のメジャーバージョンを上げた後も一致するか確認
したい場合は、リポジトリに戻って `validate.py` を一度実行すればよい。

## 入力ファイルフォーマット

### plan YAML（軌跡プラン）

plan.c のコンパイル時パラメータに対応する。`type: constant`（両端 bounce + 等速区間、
DEFINE_PLAN_CONSTANT に対応）：

| キー | 意味 |
|---|---|
| `type` | `constant` または `slow_center` |
| `half_bounce_duration_s` | 一定 jerk の反転区間 1 つの長さ（s） |
| `entire_duration_s` | 片道の総時間（s）、往復はその 2 倍 |
| `bounce_start_deg` | bounce 開始角（°）、直線区間は −該当角 から +該当角 まで |
| `gain_position_v_deg` | 位置ループゲイン Kp（V/°） |
| `gain_speed_v_s_deg` | 速度誤差ゲイン（V·s/°） |
| `center_speed_rad_s` | *統計専用*：中心 ±7.5° の線形性の参照速度 |
| `frame_duration_ms` | *統計専用*：目標フレーム時間 |

`type: slow_center`（中心低速区間 + jerk/加速度/jerk 遷移、
PLAN_10_FPS_SLOW_CENTER に対応）は上表に加えて：

| キー | 意味 |
|---|---|
| `transition_jerk_duration_s` | 遷移内の一定 jerk 区間の長さ（s） |
| `transition_acceleration_duration_s` | 遷移内の一定加速度区間の長さ（s） |
| `const_slow_half_duration_s` | 中心低速区間の半分の長さ（s） |
| `slow_top_deg` | 低速区間の中心から端点までの角度（°） |

注意：YAML の指数表記は小数点付きで書くこと（`6.3e-3`、`100.0e-3`）。
小数点なしの `1e-3` は YAML 1.1 では文字列と解釈される。

ファームウェア 6 profile に対応する設定はすべて `configs/` にあり、テンプレートとして
コピーして書き換えられる。ゲインについては、等速 profile は緩い追従
（2.5 V/°、19.845e-3 V·s/°、ファームウェアの 0.1× と 0.315× に対応）、slow_center は
フルゲイン（25.0 / 63.0e-3）を使う。

### physical YAML（物理パラメータ）

plant モデル、`sim/test_motion_compute.cpp` の `plant_t` に対応：

| キー | 意味 | 100° デフォルト | 120° デフォルト |
|---|---|---|---|
| `bumper_asymptote_deg` | 磁気バンパー位置（°） | 32.0 | 37.0 |
| `moment_of_inertia_kg_m2` | 慣性モーメント（kg·m²） | 3.15e-5 | 5.0e-5 |
| `bumper_torque_factor_nm_rad3` | バンパートルク係数（N·m·rad³、∝1/角³） | 2.0e-4 | 同左 |
| `resistance_ohm` | コイル抵抗（Ω、スイッチと配線込み） | 6.3 | 同左 |
| `inductance_h` | コイルインダクタンス（H） | 3.15e-3 | 同左 |
| `kv_rad_s_v` | モーター速度定数（rad/(s·V)） | 31.5 | 同左 |
| `initial_position_rad` | 初期角（rad、瞬時に Z を見つけないよう中心からずらす） | 0.16 | 同左 |

`bumper_asymptote_deg` と `moment_of_inertia_kg_m2` は必須、その他のキーは省略可
（上表のデフォルト値を使用）。両ファイルとも未知のキーがあれば即エラーになる
（typo 防止）。

## コード構成

```
sim2/
├── run_sim.py            CLI エントリポイント
├── server.py             ローカル Web UI サーバー（標準ライブラリ HTTP + JSON API）
├── web/index.html        単一ファイルのフロントエンド（外部依存なし、canvas インタラクティブチャート）
├── validate.py           C ファームウェア参照とのビット単位照合
├── configs/              6 つのファームウェア profile + 2 種のハードウェアのサンプル YAML
└── mirror_sim/
    ├── firmware.py       ファームウェア定数 + LOOP_CONFIG（motion_compute_internal.h）
    ├── plan.py           plan ビルダー：高レベルパラメータ → endpoints テーブル（plan.c）
    ├── controller.py     ステートマシン + plan 補間 + PD/biquad ループ（motion_compute.c, loop.c）
    ├── plant.py          物理モデル：RL コイル、慣性、磁気バンパー（test_motion_compute.cpp）
    ├── simulate.py       クローズドループランナー + TSV 入出力
    ├── stats.py          フレームレート/振幅/線形性/電力などの統計（compute_stats 移植）
    ├── plotting.py       概要と定常状態拡大の PNG
    └── config.py         YAML の読み込みと検証
```

## 移植時の重要な落とし穴（ファームウェア変更時はここも同期すること）

- 制御出力には**1 サイクルの遅延**がある：今サイクルの測定から計算した電圧は
  次サイクルで有効になる（simulate.py のループ順序は変更不可）。
- `cycle_scale` は `wall_clock_ns_start` で半周期を壁時計の整数分数に位相ロックし、
  DOWN_RAMP 位相では 2⁶³ を加算；extra は ±0x10000000 にクランプ。
- before-Z は開ループ周期が丸ごと終わり z_found が立って初めてクローズドループに
  入り、開始ランプは速度ループのみ有効（位置ゲイン 0）。
- エンコーダは 2048 counts/°、DAC 1 count = 2.5·2⁻¹⁶·20 V、出力クランプは
  ±13107 counts（±10 V）。
