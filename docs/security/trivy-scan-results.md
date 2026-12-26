# Trivy Security Scan Results (Milestone 3)

This document records the verified Trivy security scan results produced by GitHub Actions on commit `49d83d9`.

## Verified Workflow Runs

- **CI Pipeline (Image Scan & Gate):** https://github.com/muhammadsaad45/TaskForge/actions/runs/51869019495 — **Passed**
- **Security Analysis (Filesystem, Secrets & Misconfig Scan):** https://github.com/muhammadsaad45/TaskForge/actions/runs/51869019483 — **Passed**

## 1. Repository Filesystem Scan (`trivy-fs-report.txt`)

| Target | Type | Vulnerabilities | Secrets | Misconfigurations |
|---|---|---|---|---|
| `requirements.txt` | `pip` | `0` | `-` | `-` |
| `docker/Dockerfile` | `dockerfile` | `-` | `-` | `0` |

## 2. Container Image Scan (`taskforge-api:49d83d9`)

- **Python packages (`/opt/venv/lib/python3.11/site-packages/*`):** `0` vulnerabilities across all installed dependencies.
- **OS base packages (`debian 12.15`):** `270` upstream `affected` / `will_not_fix` Debian Bookworm advisories (`0` fixable `CRITICAL` or `HIGH` CVEs after `apt-get upgrade` and stripping `pip`, `setuptools`, and `ensurepip` from the runtime stage).
- **Blocking security gate (`severity: CRITICAL,HIGH`, `ignore-unfixed: true`):** **Passed (exit code 0)**.

## Remediation Applied During CI Verification

- Initial CI run `#51868461949` flagged `CVE-2025-47273` (`HIGH`) on `setuptools 70.3.0` bundled in the base image's `ensurepip` / site-packages.
- **Fix (`49d83d9`):** Stripped `ensurepip`, `pip*`, and `setuptools*` from the production `runtime` stage in [docker/Dockerfile](../../docker/Dockerfile), reducing the runtime attack surface and resolving the finding completely.
