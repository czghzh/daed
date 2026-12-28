<div align="center">
  <img src="apps/web/public/logo-rounded.png" alt="daed logo" width="120" />
  <h1>daed</h1>
  <p><strong>A modern web dashboard for dae</strong></p>

  <p>
    <a href="https://github.com/daeuniverse/daed/actions/workflows/release-please.yml"><img src="https://img.shields.io/github/actions/workflow/status/daeuniverse/daed/release-please.yml?style=for-the-badge" alt="Build Status" /></a>
    <a href="https://github.com/daeuniverse/daed/releases"><img src="https://img.shields.io/github/v/release/daeuniverse/daed?style=for-the-badge" alt="Release" /></a>
    <a href="https://github.com/daeuniverse/daed/blob/main/LICENSE"><img src="https://img.shields.io/github/license/daeuniverse/daed?style=for-the-badge" alt="License" /></a>
    <a href="https://github.com/daeuniverse/daed/pulls"><img src="https://img.shields.io/github/issues-pr-closed/daeuniverse/daed?style=for-the-badge" alt="Pull Requests" /></a>
  </p>

  <p>
    <a href="#features">Features</a> •
    <a href="#getting-started">Getting Started</a> •
    <a href="#development">Development</a> •
    <a href="#contributing">Contributing</a> •
    <a href="#license">License</a>
  </p>
</div>

---

## 📸 Screenshots

<details open>
<summary><b>Desktop Screenshots</b></summary>

|                                Setup                                |                                   Orchestrate                                   |
| :-----------------------------------------------------------------: | :-----------------------------------------------------------------------------: |
| <img src="docs/screenshots/pc/setup.png" alt="setup" width="400" /> | <img src="docs/screenshots/pc/orchestrate.png" alt="orchestrate" width="400" /> |

</details>

<details>
<summary><b>Mobile Screenshots</b></summary>

|                                  Setup                                  |                                     Orchestrate                                     |
| :---------------------------------------------------------------------: | :---------------------------------------------------------------------------------: |
| <img src="docs/screenshots/mobile/setup.png" alt="setup" width="200" /> | <img src="docs/screenshots/mobile/orchestrate.png" alt="orchestrate" width="200" /> |

</details>

---

## ✨ Features

- 🎨 **Beautiful UI** — Modern, intuitive interface with light/dark mode support
- ⌨️ **Keyboard First** — Built-in keyboard navigation and shortcuts for power users
- 📱 **Responsive** — Fully mobile-friendly design
- 🚀 **Fast** — Built with React and optimized for performance

## 🌐 Online Demo

Try daed directly in your browser without installation:

**🔗 [daeuniverse.github.io/daed](https://daeuniverse.github.io/daed)**

> ⚠️ **Important:** Since GitHub Pages uses HTTPS, your dae-wing backend must also be served over HTTPS. Browsers block mixed content (HTTPS page connecting to HTTP backend). Configure a reverse proxy with TLS or use a self-signed certificate for local development.

## 🚀 Getting Started

Please refer to the [Quick Start Guide](./docs/getting-started.md) to start using daed right away!

## 📦 OpenWrt / ImmortalWrt 一键安装（本仓库修复版）

本 fork 已整合 `dae-wing`（`b089b568`）与 `dae-core v2.1.3`，并修复了 Linux 6.18 Clang 22+ eBPF 校验失败、`conn_state_map` 泄漏（`#1187`）、`nodeLatencyCache` 无界增长及峰值堆内存归还等问题。

在开启了 **BTF（`CONFIG_DEBUG_INFO_BTF=y`）** 与 **BPF LSM** 的 OpenWrt / ImmortalWrt 路由器终端（`aarch64/arm64` 或 `x86_64/amd64`）直接执行（推荐国内宽带使用带镜像加速的版本，脚本内部下载二进制时也会自动回退到可用镜像并做 SHA-256 校验）：

```sh
wget -qO- https://v4.gh-proxy.org/https://raw.githubusercontent.com/czghzh/daed/main/install/install-openwrt.sh | sh
```

如果网络可直连 GitHub，也可以直接执行：

```sh
wget -qO- https://raw.githubusercontent.com/czghzh/daed/main/install/install-openwrt.sh | sh
```

脚本（[install/install-openwrt.sh](./install/install-openwrt.sh)）会自动完成：
1. 通过 `apk` 或 `opkg` 安装 `luci-app-daed` 与 `luci-i18n-daed-zh-cn`（含所需 `kmod` 与 `geodata`）；
2. 从本仓库 [Releases](https://github.com/czghzh/daed/releases) 下载对应架构二进制并做 `SHA256SUMS` 校验后替换 `/usr/bin/daed`；
3. 自动建立 `/etc/daed/{geoip,geosite}.dat` 软链接（不覆盖已有自定义文件）；
4. 检测到总内存 `≤ 600 MiB` 时自动在 `/etc/init.d/daed` 写入 `GOMEMLIMIT=75MiB`，并将 `/etc/daed` 加入 `/etc/sysupgrade.conf`；
5. 启用并启动服务，随后可访问 `http://<路由器IP>:2023`。

> ⚠️ 平时执行 `apk upgrade` 时请勿将 `daed` 升级回源里的旧包，否则会被重新覆盖；若不慎覆盖，重新执行一次上面的安装命令即可。

## 🐳 Docker Deployment

Pull the prebuilt image:

```bash
docker pull ghcr.io/daeuniverse/daed
```

Run the container:

```bash
docker run -d \
    --privileged \
    --network=host \
    --pid=host \
    --restart=always \
    -v /sys:/sys \
    -v /etc/daed:/etc/daed \
    --name=daed \
    ghcr.io/daeuniverse/daed:latest
```

Or use Docker Compose:

```yaml
# docker-compose.yml
services:
  daed:
    image: ghcr.io/daeuniverse/daed
    container_name: daed
    privileged: true
    network_mode: host
    pid: host
    restart: always
    volumes:
      - /sys:/sys
      - /etc/daed:/etc/daed
```

```bash
docker compose up -d
```

Access the dashboard at `http://localhost:2023`.

## 💻 Development

### Prerequisites

- [Node.js](https://nodejs.org/) >= 20
- [pnpm](https://pnpm.io/) >= 9

### Setup

```bash
# Clone the repository
git clone https://github.com/daeuniverse/daed.git
cd daed

# Install dependencies
pnpm install

# Start development server
pnpm dev
```

### Available Scripts

| Command        | Description              |
| -------------- | ------------------------ |
| `pnpm dev`     | Start development server |
| `pnpm build`   | Build for production     |
| `pnpm lint`    | Lint and fix code        |
| `pnpm codegen` | Generate GraphQL types   |

## 🤝 Contributing

Contributions are welcome! Whether it's bug reports, feature requests, or pull requests — all are appreciated.

Please read our [Contributing Guide](./CONTRIBUTING.md) before submitting a PR.

Special thanks to all [contributors](https://github.com/daeuniverse/daed/graphs/contributors)! ❤️

<a href="https://github.com/daeuniverse/daed/graphs/contributors">
  <img src="https://contrib.rocks/image?repo=daeuniverse/daed" alt="Contributors" />
</a>

## 📄 License

This project is dual licensed:

- Frontend (daed): [MIT License](./LICENSE)
- Backend (dae-wing): [AGPL-3.0 License](https://github.com/daeuniverse/dae-wing/blob/main/LICENSE)

---

<div align="center">
  Made with ❤️ by <a href="https://github.com/daeuniverse">@daeuniverse</a>
</div>
