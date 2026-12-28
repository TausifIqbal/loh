# Build stage: compile htslib and bcftools 1.25 from source, installed under /opt/bcftools
FROM ubuntu:24.04 AS build

ARG HTSLIB_VERSION=1.25
ARG BCFTOOLS_VERSION=1.25
ARG PREFIX=/opt/bcftools
ENV DEBIAN_FRONTEND=noninteractive

# Compilers, build tools, and the -dev headers needed to compile htslib and bcftools
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        # gcc and make, used to compile the C sources
        build-essential \
        # CA certificates so curl can verify the GitHub HTTPS downloads
        ca-certificates \
        # downloads the htslib and bcftools release tarballs
        curl \
        # lets configure locate htslib.pc when building bcftools
        pkg-config \
        # BGZF compression (VCF.gz, BAM); required by htslib
        zlib1g-dev \
        # faster deflate/inflate than zlib; optional
        libdeflate-dev \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /src

# htslib first, installed into ${PREFIX} so bcftools can find it
RUN curl -fsSL -o htslib.tar.bz2 \
        https://github.com/samtools/htslib/releases/download/${HTSLIB_VERSION}/htslib-${HTSLIB_VERSION}.tar.bz2 \
    && tar -xjf htslib.tar.bz2 \
    && cd htslib-${HTSLIB_VERSION} \
    && ./configure --prefix=${PREFIX} --disable-bz2 --disable-lzma --disable-libcurl \
    && make -j"$(nproc)" \
    && make install

# bcftools, linked against the htslib installed above
# CPPFLAGS/LDFLAGS point the compiler at the htslib headers and library installed above;
# --with-htslib=system uses that copy instead of a bundled one
RUN curl -fsSL -o bcftools.tar.bz2 \
        https://github.com/samtools/bcftools/releases/download/${BCFTOOLS_VERSION}/bcftools-${BCFTOOLS_VERSION}.tar.bz2 \
    && tar -xjf bcftools.tar.bz2 \
    && cd bcftools-${BCFTOOLS_VERSION} \
    && CPPFLAGS="-I${PREFIX}/include" \
       LDFLAGS="-L${PREFIX}/lib -Wl,-rpath,${PREFIX}/lib" \
       ./configure --prefix=${PREFIX} --with-htslib=system \
    && make -j"$(nproc)" \
    && make install

# Runtime stage: compiled binaries and shared libraries only, no compilers or -dev headers
FROM ubuntu:24.04
ARG PREFIX=/opt/bcftools
ENV DEBIAN_FRONTEND=noninteractive

# Shared libraries the compiled binaries load at startup (the runtime counterparts of the -dev packages above)
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        # procps provides `ps`, which Nextflow uses to collect task metrics
        procps \
        # runtime library for zlib1g-dev (BGZF compression)
        zlib1g \
        # runtime library for libdeflate-dev (faster deflate)
        libdeflate0 \
    && rm -rf /var/lib/apt/lists/*

COPY --from=build ${PREFIX} ${PREFIX}
ENV PATH=${PREFIX}/bin:$PATH
