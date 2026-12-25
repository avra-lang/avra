# The smallest Linux a clone of this tree bootstraps on: clang, LLVM, zstd, zlib, xz and git. No make; python3
# stands only because clang's package asks for it, and nothing here runs it. The tree is mounted or copied in, then `./conjure`.
#
#   docker build -t avra-linux bootstrap/linux
#   git archive HEAD | docker run --rm -i avra-linux sh -c 'tar x && ./conjure'
FROM debian:trixie-slim
RUN apt-get update -qq \
 && apt-get install -y -qq --no-install-recommends ca-certificates curl \
 && curl -fsSL https://apt.llvm.org/llvm-snapshot.gpg.key -o /etc/apt/trusted.gpg.d/llvm.asc \
 && echo "deb http://apt.llvm.org/trixie/ llvm-toolchain-trixie-22 main" > /etc/apt/sources.list.d/llvm.list \
 && apt-get update -qq \
 && apt-get install -y -qq --no-install-recommends clang-22 llvm-22-dev libzstd-dev zlib1g-dev xz-utils g++ git \
 && ln -s /usr/lib/llvm-22/bin/clang /usr/local/bin/clang
WORKDIR /avra
