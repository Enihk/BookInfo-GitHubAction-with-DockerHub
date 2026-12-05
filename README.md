# Istio Bookinfo: Image Building & CI/CD Pipeline

This project demonstrates a complete CI/CD pipeline for the Istio Bookinfo microservices. It focuses on two goals:
1. **Workflow:** Building images locally, pushing code to GitHub, running automated builds via GitHub Actions, and publishing to Docker Hub.
2. **Comparison:** Benchmarking the build time and final image size between the default upstream Dockerfiles and custom `scratch`-based Dockerfiles.

## Overall Workflow

![Workflow](./images/workflow.png)

# The Scratch Concept

The default Bookinfo images are built on Debian-based images (e.g., `python:3.13-slim`). To minimize the attack surface and size, the `scratch/` Dockerfiles build from an empty image (`FROM scratch`) and unpack the Alpine mini root filesystem.

### Key Requirements for the Scratch Variants
* **DNS Resolution:** Alpine uses `musl libc`, which requires `/etc/nsswitch.conf` to resolve hostnames. Every scratch Dockerfile injects this file.
* **Runtime Dependencies:** Only the essential runtime is installed (e.g., `ruby`, `nodejs`, `openjdk17-jre-headless`).
* **Runtime Flag:** The `details` service requires the `--add-host localhost:127.0.0.1` flag when run locally, as `musl` resolves the bind address via `/etc/hosts`.

---

## Comparison Results

Measured during a GitHub Actions run on `ubuntu-latest`.

### Image Size & Build Time

| Service | Variant | Build Time | Image Size (MB) | Size Reduction |
| :--- | :--- | :--- | :--- | :--- |
| **details** | original | 7s | 77.8 MB | - |
| **details** | scratch | 10s | 18.7 MB | ↓ 76% |
| **productpage** | original | 26s | 64.7 MB | - |
| **productpage** | scratch | 40s | 181.2 MB | ↑ 180% |
| **ratings** | original | 12s | 84.7 MB | - |
| **ratings** | scratch | 9s | 32.5 MB | ↓ 62% |
| **reviews** | original | 21s | 159.4 MB | - |
| **reviews** | scratch | 22s | 139.9 MB | ↓ 12% |

### Key Observations
* **Ruby (`details`) & Node.js (`ratings`):** The scratch approach is highly effective, stripping away the Debian userland and reducing image sizes by 62% to 76%.
* **Java (`reviews`):** The reduction is modest (12%). This is because the Open Liberty kernel and Java 17 JRE are inherently large, dominating the final image size.
* **Python (`productpage`):** The scratch image is larger than the original. Compiling Python C-extensions (like `gevent` and `cryptography`) on Alpine requires pulling in `build-base` and development headers. To fix this, a multi-stage build would be needed to compile the wheels separately and copy only the final packages.

---

## Local Development & Build

### 1. Clone the Source
```bash
git clone https://github.com/istio/istio.git
cd istio/samples/bookinfo
```

### 2. Build Locally
```bash
# Original variants
docker build -f src/details/Dockerfile -t details:original src/details
docker build -f src/ratings/Dockerfile -t ratings:original src/ratings

# Scratch variants (Build context is the repo root)
docker build -f scratch-file/details.Dockerfile -t details:scratch .
docker build -f scratch-file/ratings.Dockerfile -t ratings:scratch .
```

### 3. Run Locally
```bash
# Note: details requires --add-host due to musl libc
docker run --rm -p 9080:9080 --add-host localhost:127.0.0.1 details:scratch

# Test:
curl http://localhost:9080/details/0
```

---

## CI/CD Pipeline (GitHub Actions)

The workflow is defined in `.github/workflows/build.yaml`. On every push to `main`, it:

1. **Calculates SemVer:** Queries Docker Hub to find the latest existing tag (e.g., `0.0.1`) and increments the patch version (e.g., `0.0.2`).
2. **Builds & Measures:** Builds both `original` and `scratch` variants, using shell timers to record build time and `docker inspect` to record image size.
3. **Pushes to Docker Hub:** Pushes the images with both the new SemVer tag and `latest`.

### Required GitHub Secrets
* `DOCKERHUB_TOKEN` (A Personal Access Token with Read & Write permissions).