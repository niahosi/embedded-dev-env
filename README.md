# 嵌入式 Docker 开发环境同步方案

基于当前宿主机环境（Ubuntu 24.04 + GCC 13 + `arm-none-eabi-gcc` + `clangd` 18 + `clang-format` 18 + Python 3.12）生成，已预置你当前的 `.clang-format`、通用 `clangd` 配置与 Python 用户依赖。

## 一、快速构建与使用

### 1. 构建镜像
```bash
cd docker-dev-env
docker build -t embedded-dev:24.04 .
```

### 2. 启动开发容器
方式一：命令行（使用 `docker compose`，自动挂载上级工程目录和本机 SSH Agent）：
```bash
docker compose run --rm dev
```

方式二：在 VS Code / Antigravity 中使用 Dev Containers：
- 将 `.devcontainer/` 复制到你的工作区根目录，或直接打开本目录选择 **Reopen in Container**。

---

## 二、同步到其他电脑

### 方式 A：通过镜像仓库（推荐，日常最省心）
```bash
# 本机打标签并推送（以 ghcr.io 为例，也可换 Docker Hub / 阿里云镜像仓库）
docker tag embedded-dev:24.04 ghcr.io/<你的用户名>/embedded-dev:24.04
docker push ghcr.io/<你的用户名>/embedded-dev:24.04

# 其他电脑拉取并启动
docker pull ghcr.io/<你的用户名>/embedded-dev:24.04
docker run -it --rm -v "$(pwd):/workspace" ghcr.io/<你的用户名>/embedded-dev:24.04 bash
```

### 方式 B：离线压缩包传输（内网或无仓库场景）
```bash
# 本机导出
docker save embedded-dev:24.04 | gzip > embedded-dev-24.04.tar.gz

# 另一台电脑导入
docker load -i embedded-dev-24.04.tar.gz
```

---

## 三、以后改顺手了配置，怎么自动同步？

推荐采用 **“单一真相源 + 一键同步”** 的习惯：

### 做法 1：把本机配置自动采集回仓库再推送（最直接）
平时你在本机调顺手了 `.clang-format`、`~/.config/clangd/config.yaml`、`~/.gdbinit` 或新装了 Python 包，只需运行：
```bash
# 仅采集最新配置到 dotfiles/ 和 requirements.txt
./scripts/sync-configs.sh

# 采集 + 本地重打镜像 + 推送到镜像仓库（一步到位）
./scripts/sync-configs.sh --build --push ghcr.io/<你的用户名>/embedded-dev:24.04
```
> 提示：由于 `Dockerfile` 中把 `COPY dotfiles/...` 放在最后几层，**只改配置重新 build 只需 1~2 秒**（前面的 `apt` 和 `pip` 全部命中 Docker 缓存）。

### 做法 2：配合 GitHub Actions（连本机 `docker build` 都省了）
1. 将 `docker-dev-env/` 初始化为独立 Git 仓库并推送到 GitHub（使用本机 SSH：`git@github.com:<owner>/<repo>.git`）。
2. 以后改完配置，运行 `./scripts/sync-configs.sh` → `git commit && git push`。
3. 仓库里的 `.github/workflows/build-image.yml` 会自动在云端构建并更新 `ghcr.io/<你的用户名>/embedded-dev:24.04`。
4. 其他电脑只需执行 `docker pull` 即可拿到最新配置。

### 做法 3：让本机也直接用 `dotfiles/`（彻底避免本机与容器不同步）
把本机的全局配置软链到 `docker-dev-env/dotfiles/`，这样你在本机改的就是仓库里的文件，改完只需 `git push`：
```bash
ln -sf /home/jove/workspace/01-Projects/Embedded/docker-dev-env/dotfiles/.clang-format ~/.clang-format
mkdir -p ~/.config/clangd
ln -sf /home/jove/workspace/01-Projects/Embedded/docker-dev-env/dotfiles/clangd/config.yaml ~/.config/clangd/config.yaml
ln -sf /home/jove/workspace/01-Projects/Embedded/docker-dev-env/dotfiles/.gdbinit ~/.gdbinit
```
