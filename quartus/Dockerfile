# A small Linux with the libraries Quartus needs. Quartus itself is NOT in this image: Altera's licence
# does not let it be passed on, so it lives in a Docker volume on this Mac only (see setup.sh).
FROM --platform=linux/amd64 ubuntu:22.04
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
      libglib2.0-0 libsm6 libice6 libxext6 libxrender1 libxft2 libxt6 libxmu6 libxi6 libxtst6 libxfixes3 \
      libxcursor1 libxinerama1 libxrandr2 libxdamage1 libxcomposite1 libfontconfig1 libfreetype6 libgl1 \
      libglu1-mesa zlib1g libpng16-16 libnss3 libxshmfence1 libncurses5 ca-certificates locales make file perl \
    && locale-gen en_US.UTF-8 && rm -rf /var/lib/apt/lists/*
ENV LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8 QUARTUS_ROOTDIR=/opt/altera/quartus \
    PATH=/opt/altera/quartus/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
WORKDIR /work
