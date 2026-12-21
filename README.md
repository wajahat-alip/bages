# bages

Automated GitHub Actions workflows and helper scripts for unlocking GitHub achievement badges (**Pull Shark**, **Pair Extraordinaire**, **YOLO**, and **Quickdraw**), inspired by [EliseyRotar/github-achievements](https://github.com/EliseyRotar/github-achievements).

## Setup (Personal Access Token)

GitHub Actions' built-in `GITHUB_TOKEN` creates PRs as `github-actions[bot]`, which does not credit your personal GitHub account for Pull Shark or Pair Extraordinaire. Configure a Personal Access Token (PAT) with `repo` permissions:

1. Create a token in GitHub: **Settings -> Developer settings -> Personal access tokens -> Tokens (classic)** -> generate a token with the **`repo`** scope (also add **`workflow`** if you push workflow file edits from your machine).
   - Fine-grained PATs also work with **Read and write** permissions for **Contents**, **Pull requests**, and **Issues** on this repository.
2. Add the token as a repository secret named **`GH_PAT`**:
   - Open this repository on GitHub -> **Settings -> Secrets and variables -> Actions -> New repository secret**
   - Name: `GH_PAT`
   - Secret: paste your token

> Make sure branch protection rules on `main` do not require external pull request approvals so automated merges and `yolo` merges can complete without review.

---

## Included GitHub Actions Workflows

| Workflow | File | Trigger | Purpose |
|---|---|---|---|
| **Pull Shark** | `.github/workflows/pull-shark.yml` | Manual (`workflow_dispatch`) | Creates N branches, commits log entries, opens PRs, and merges them automatically |
| **Pair Extraordinaire** | `.github/workflows/pair-extraordinaire.yml` | Manual (`workflow_dispatch`) | Same flow with `Co-authored-by:` commit trailers |
| **YOLO** | `.github/workflows/yolo.yml` | PR labeled `yolo` | Immediately merges open, non-draft PRs without review |
| **Pull Shark Auto-Merge** | `.github/workflows/pull-shark-auto.yml` | PR labeled `auto-merge` | Immediately merges open, non-draft PRs labeled `auto-merge` |
| **Quickdraw** | `.github/workflows/quickdraw.yml` | Manual (`workflow_dispatch`) | Opens an issue and closes it immediately |
| **Bootstrap Labels** | `.github/workflows/bootstrap-labels.yml` | Push / manual | Ensures `yolo` and `auto-merge` labels exist in the repository |

---

## How to Unlock Each Badge

### Pull Shark
- **Tiers:** Base (2) · Bronze (16) · Silver (128) · Gold (1024)
- **Via Actions:** Go to **Actions -> Pull Shark -> Run workflow**, set `count` (e.g. `2` or `16`), and run.
- **Via Script:**
  ```bash
  ./scripts/get-pull-shark.sh <owner> <repo> <pat_token> <count>
  ```

### Pair Extraordinaire
- **Tiers:** Base (1) · Bronze (10) · Silver (24) · Gold (48)
- **Requirement:** `coauthor_email` must belong to a **different** GitHub account (verified email or `ID+username@users.noreply.github.com`). GitHub ignores self-co-authoring.
- **Via Actions:** Go to **Actions -> Pair Extraordinaire -> Run workflow**, enter `count`, `coauthor_name`, and `coauthor_email`, and run.
- **Via Script:**
  ```bash
  ./scripts/get-pair-extraordinaire.sh <owner> <repo> <pat_token> <count> "<coauthor-name>" "<coauthor-email>"
  ```

### YOLO
- **Tiers:** One-time badge
- **Usage:**
  1. Open any pull request in this repository (do not request a review).
  2. Apply the **`yolo`** label to the PR.
  3. `.github/workflows/yolo.yml` merges the PR automatically without review.

### Quickdraw
- **Tiers:** One-time badge
- **Usage:** Either trigger **Actions -> Quickdraw -> Run workflow**, open an issue with the **Quickdraw Test** issue template and close it immediately, or run:
  ```bash
  ./scripts/get-quickdraw.sh <owner> <repo> <pat_token>
  ```

---

## Notes

- Profile badges typically update within **24 hours**.
- If earning badges on a private repository, enable **Include private contributions on my profile** in GitHub profile settings.

<!-- Updated: 2026-12-21 -->
