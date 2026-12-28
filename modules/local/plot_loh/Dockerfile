FROM python:3.12.13-slim

# procps provides `ps`, which Nextflow calls to collect task metrics
RUN apt-get update \
    && apt-get install -y --no-install-recommends procps \
    && rm -rf /var/lib/apt/lists/*

# Pinned numpy and pandas versions used across the BAFLOH Python modules
RUN pip install --no-cache-dir \
        numpy==2.4.4 \
        pandas==3.0.3 \
        matplotlib==3.10.9

COPY plot_loh.py /usr/local/bin/plot_loh.py
RUN chmod +x /usr/local/bin/plot_loh.py
