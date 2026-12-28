---
paths:
  - "**/Dockerfile"
  - "**/Dockerfile.*"
  - "**/.dockerignore"
---

# Dockerfile rules

## Build pattern

- Use a multi-stage build when compiling software. The runtime stage contains only the installed binaries and their shared libraries, with no compilers or `-dev` headers.
- Python modules can be a single stage on a `python:<version>-slim` base.

## Runtime stage conventions

- Put installed binaries on `PATH` (e.g. `/usr/local/bin`, or `ENV PATH=<prefix>/bin:$PATH`).
- Copy only the built executables and required resources from the build stage.
- Include `procps` (`ps`) in images used by Nextflow. Nextflow uses it to collect task metrics.
- No `ENTRYPOINT` or `CMD` — binaries are invoked directly.
- No `EXPOSE` — these are CLI tools, not services.
- No non-root user creation — containers are run with `--user $(id -u):$(id -g)` at runtime.

## Conventions

- Pin base image tags and dependency versions to stable releases.
- Order commands from least to most frequently changing (maximize layer caching).
- Chain `apt-get update && apt-get install` in a single `RUN` to avoid stale caches.
- Sort multi-line arguments alphabetically.
- Use `COPY` over `ADD` unless extracting archives.
- Use `ENV` for environment variables, `WORKDIR` for working directory.
- Never put credentials in Dockerfiles — use Docker secrets (`--mount=type=secret`).
- Use `.dockerignore` to reduce build context size.

## Building

```bash
docker build -t <module>:local modules/local/<module>
docker run --rm --user $(id -u):$(id -g) <module>:local <binary> --help
```

## References

- [Docker best practices](https://docs.docker.com/develop/develop-images/dockerfile_best-practices/)
- [Dockerfile best practices for security](https://sysdig.com/blog/dockerfile-best-practices/)
