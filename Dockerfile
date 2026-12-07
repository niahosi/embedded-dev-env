# 嵌入式全套开发环境镜像（基于 Ubuntu 24.04）
# 已根据宿主机手动安装清单同步：GCC / ARM 交叉链 / LLVM / 构建工具 / 调试烧录 / 串口 / Node 24 / Python / CLI 工具
FROM ubuntu:24.04

ENV DEBIAN_FRONTEND=noninteractive
ENV TZ=Asia/Shanghai
ENV LANG=zh_CN.UTF-8
ENV LC_ALL=zh_CN.UTF-8

# 默认使用清华镜像源（启用 main/restricted/universe/multiverse 及更新源）；海外可传 --build-arg APT_MIRROR=archive.ubuntu.com
ARG APT_MIRROR=mirrors.tuna.tsinghua.edu.cn
ARG PIP_INDEX_URL=https://pypi.tuna.tsinghua.edu.cn/simple
RUN rm -f /etc/apt/sources.list.d/ubuntu.sources \
    && printf "deb http://%s/ubuntu noble main restricted universe multiverse\ndeb http://%s/ubuntu noble-updates main restricted universe multiverse\ndeb http://%s/ubuntu noble-backports main restricted universe multiverse\ndeb http://%s/ubuntu noble-security main restricted universe multiverse\n" \
        "${APT_MIRROR}" "${APT_MIRROR}" "${APT_MIRROR}" "${APT_MIRROR}" > /etc/apt/sources.list

# 1. 基础工具、中文 locale 与 CLI 效率工具
RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates \
    curl \
    gnupg \
    lsb-release \
    tzdata \
    language-pack-zh-hans \
    git \
    git-lfs \
    zsh \
    tmux \
    ripgrep \
    fd-find \
    jq \
    tree \
    htop \
    tldr \
    rsync \
    unzip \
    zip \
    && locale-gen zh_CN.UTF-8 \
    && rm -rf /var/lib/apt/lists/*

# 2. C/C++、LLVM(clangd/clang-format/clang-tidy)、构建工具与单元测试库
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    gcc \
    g++ \
    gdb \
    gdb-multiarch \
    pkg-config \
    libgtest-dev \
    clang \
    clangd \
    clang-format \
    clang-tidy \
    make \
    cmake \
    ninja-build \
    bear \
    tup \
    ccache \
    cppcheck \
    && rm -rf /var/lib/apt/lists/*

# 3. 嵌入式交叉编译链、仿真器、烧录调试与串口通信工具
RUN apt-get update && apt-get install -y --no-install-recommends \
    gcc-arm-none-eabi \
    binutils-arm-none-eabi \
    libnewlib-arm-none-eabi \
    gcc-arm-linux-gnueabi \
    gcc-arm-linux-gnueabihf \
    g++-arm-linux-gnueabihf \
    gcc-aarch64-linux-gnu \
    g++-aarch64-linux-gnu \
    device-tree-compiler \
    u-boot-tools \
    can-utils \
    srecord \
    openocd \
    stlink-tools \
    qemu-system-arm \
    minicom \
    picocom \
    tio \
    socat \
    usbutils \
    && rm -rf /var/lib/apt/lists/*

# 4. Node.js 24.x（与宿主机 NodeSource 源保持一致）
RUN curl -fsSL https://deb.nodesource.com/setup_24.x | bash - \
    && apt-get install -y --no-install-recommends nodejs \
    && rm -rf /var/lib/apt/lists/*

# 5. Python 3 与统一虚拟环境
RUN apt-get update && apt-get install -y --no-install-recommends \
    python3 \
    python3-pip \
    python3-venv \
    python-is-python3 \
    python3-tk \
    && rm -rf /var/lib/apt/lists/*

RUN python3 -m venv /opt/venv
ENV PATH="/opt/venv/bin:$PATH"
COPY requirements.txt /tmp/requirements.txt
RUN pip install --no-cache-dir -i "${PIP_INDEX_URL}" --upgrade pip \
    && pip install --no-cache-dir -i "${PIP_INDEX_URL}" -r /tmp/requirements.txt pyserial \
    && rm -f /tmp/requirements.txt

# 6. 放置全局兜底的 .clang-format（根目录不会被 /workspace 挂载覆盖）
COPY dotfiles/.clang-format /.clang-format

# 7. 确保存在非 root 用户 ubuntu (UID=1000)，避免挂载代码后权限变 root
RUN id -u ubuntu >/dev/null 2>&1 || useradd -m -s /bin/bash -u 1000 ubuntu
USER ubuntu
WORKDIR /workspace

# 8. 复制个人风格配置到用户目录
RUN mkdir -p /home/ubuntu/.config/clangd
COPY --chown=ubuntu:ubuntu dotfiles/.clang-format /home/ubuntu/.clang-format
COPY --chown=ubuntu:ubuntu dotfiles/clangd/config.yaml /home/ubuntu/.config/clangd/config.yaml
COPY --chown=ubuntu:ubuntu dotfiles/.gdbinit /home/ubuntu/.gdbinit
COPY --chown=ubuntu:ubuntu dotfiles/.gitconfig /home/ubuntu/.gitconfig
COPY --chown=ubuntu:ubuntu dotfiles/.bashrc.custom /home/ubuntu/.bashrc.custom
COPY --chown=ubuntu:ubuntu dotfiles/.tmux.conf /home/ubuntu/.tmux.conf

# 在 .bashrc 末尾加载自定义 Shell 配置；同时为 Ubuntu 的 fdfind 创建 fd 别名
RUN echo '[ -f "$HOME/.bashrc.custom" ] && source "$HOME/.bashrc.custom"' >> /home/ubuntu/.bashrc \
    && echo 'alias fd="fdfind"' >> /home/ubuntu/.bashrc

CMD ["bash"]
