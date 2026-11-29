# Floci AWS Lab — Terraform & GitHub Actions CI/CD (Self-Hosted Windows Runner)

An end-to-end lab setup for practicing Infrastructure-as-Code (IaC) CI/CD with **Floci** (local AWS emulator on `http://localhost:4566`), **Terraform**, a **Windows self-hosted GitHub Actions runner**, **Pull Request branch governance (**`CODEOWNERS` **+ Rulesets)**, and **shared Terraform state** for collaboration (such as with `@KD2Code`).

> **Lab Note:** This guide is tailored for a local learning lab running against Floci on a Windows machine with state tracked in Git via a Personal Access Token (PAT). Never store real cloud credentials, production secrets, or sensitive values in `terraform.tfstate` inside a repository—especially a public one.

---

## Architecture Overview

- **Local AWS Emulator (Floci):** Runs locally at `http://localhost:4566` and emulates AWS control-plane APIs (such as EC2) for safe, free local testing without real AWS billing or live VM SSH daemons.
- **Self-Hosted Windows Runner:** Executes GitHub Actions jobs directly on your Windows host (`NIKHIL-PC`) using PowerShell (`pwsh`), allowing the pipeline to reach `http://localhost:4566`.
- **PR & Branch Governance:** Enforces Pull Requests, status checks (`terraform-plan`), and peer review (`CODEOWNERS` + `protect-main` ruleset) before merging into `main`.
- **Shared State via Git + PAT:** Commits `terraform.tfstate` back to `main` after `terraform apply` using a repository secret (`GH_PAT`) and a ruleset bypass entry so collaborators see the current state on subsequent PRs.

---

## Prerequisites

1. **GitHub Account & Repository:** A GitHub repository (e.g., `floci-aws-lab`) with collaborator access configured (e.g., `@KD2Code`).
2. **Windows Host with VS Code:** Windows machine with **VS Code**, **Git for Windows**, and **PowerShell (**`pwsh`**)** installed.
3. **Terraform CLI:** Installed and available on your Windows `PATH` (`terraform version`).
4. **AWS CLI (optional, for inspection):** Installed and available on `PATH` (`aws --version`) to inspect Floci resources via `--endpoint-url=http://localhost:4566`.
5. **Floci Emulator:** Running and reachable at `http://localhost:4566`.

---

## Step-by-Step Setup From Scratch

### Step 1: Clone the Repository and Create Base Project Files

Open a terminal in VS Code (for example, `D:\Labs\floci-aws-lab`) and initialize your local repository structure:

```powershell
git clone https://github.com/<your-username>/floci-aws-lab.git
Set-Location floci-aws-lab
```

Create a `.gitignore` file that ignores `.terraform/` and temporary plan files while allowing `terraform.tfstate` to be tracked for this lab:

```gitignore
.terraform/
*.tfplan
# *.tfstate
# *.tfstate.*
```

Create a `CODEOWNERS` file (in the repository root or `.github/CODEOWNERS`) so changes require review from the designated owner(s):

```text
* @<your-github-username>
```

---

### Step 2: Configure Terraform for Floci (`main.tf`)

Create `main.tf` configuring the AWS provider against Floci (`http://localhost:4566`) and defining your EC2 instance resource(s):

```hcl
terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region                      = "us-east-1"
  access_key                  = "test"
  secret_key                  = "test"
  skip_credentials_validation = true
  skip_metadata_api_check     = true
  skip_requesting_account_id  = true

  endpoints {
    ec2 = "http://localhost:4566"
  }
}

resource "aws_instance" "primary_ec2" {
  ami           = "ami-12345678"
  instance_type = "t3.micro"

  tags = {
    Name      = "floci-primary-ec2"
    ManagedBy = "Terraform"
  }
}
```

Initialize Terraform locally:

```powershell
terraform init
terraform validate
```

---

### Step 3: Set Up the Windows Self-Hosted GitHub Actions Runner

1. On **github.com**, open your repository and go to **Settings &gt; Actions &gt; Runners &gt; New self-hosted runner**.
2. Select **Windows** and **x64**, then follow the download and configuration commands in PowerShell (for example, inside `C:\actions-runner`).
3. During `./config.cmd`:
   - Enter your repository URL and registration token.
   - Give the runner a clear name (for example, `NIKHIL-PC`).
   - Accept the default work folder (`_work`) or specify your preferred folder.
   - Choose to configure it as a **Windows service** and start it so it stays online in the background.
4. Verify in **Settings &gt; Actions &gt; Runners** on GitHub that your runner shows **Idle** (online).

---

### Step 4: Create a Personal Access Token (PAT) and Repository Secret

GitHub only shows a Personal Access Token once when you create it, so copy it immediately into your GitHub repository secret.

1. Click your profile avatar in the top-right of **github.com** &gt; **Settings** &gt; **Developer settings** &gt; **Personal access tokens**.
2. Choose **Fine-grained tokens** (recommended) or **Tokens (classic)** and click **Generate new token**:
   - **Fine-grained token:** Name it (e.g., `floci-lab-state-push`), set expiration, select **Only select repositories** &gt; `floci-aws-lab`, and under **Repository permissions**, set **Contents** to **Read and write**.
   - **Classic token:** Select the `repo` scope.
3. Copy the generated token immediately.
4. In your repository on **github.com**, go to **Settings &gt; Secrets and variables &gt; Actions**, click **New repository secret**, name it `GH_PAT`, paste the token, and save.

---

### Step 5: Configure Branch Protection (`protect-main` Ruleset)

1. Go to **Settings &gt; Rules &gt; Rulesets** and create (or edit) the `protect-main` ruleset targeting `main`.
2. Enable rules such as:
   - **Require a pull request before merging** (and required approvals / code owner review as desired).
   - **Require status checks to pass before merging** and add `terraform-plan`.
3. Under **Bypass list**, click **+ Add bypass** and add your GitHub user account (`<your-github-username>`) so `GH_PAT` can push updated `terraform.tfstate` commits back to `main` during `terraform-apply`.
4. Save the ruleset.

---

### Step 6: Add the GitHub Actions Workflow (`.github/workflows/terraform.yml`)

Create `.github/workflows/terraform.yml`:

```yaml
name: Terraform Floci CI/CD

on:
  pull_request:
    branches: [ main ]
  push:
    branches: [ main ]

jobs:
  terraform-plan:
    if: github.event_name == 'pull_request'
    runs-on: self-hosted
    defaults:
      run:
        shell: pwsh
    steps:
      - name: Checkout PR branch
        uses: actions/checkout@v4

      - name: Terraform Init
        run: terraform init

      - name: Terraform Validate
        run: terraform validate

      - name: Terraform Plan
        run: |
          terraform plan -no-color -out=tfplan | Tee-Object -FilePath tfplan.txt
          "### Terraform Plan Output" | Out-File -FilePath $env:GITHUB_STEP_SUMMARY -Encoding utf8
          '```hcl' | Out-File -FilePath $env:GITHUB_STEP_SUMMARY -Append -Encoding utf8
          Get-Content -Path tfplan.txt | Out-File -FilePath $env:GITHUB_STEP_SUMMARY -Append -Encoding utf8
          '```' | Out-File -FilePath $env:GITHUB_STEP_SUMMARY -Append -Encoding utf8

  terraform-apply:
    if: github.event_name == 'push' && github.ref == 'refs/heads/main'
    runs-on: self-hosted
    permissions:
      contents: write
    defaults:
      run:
        shell: pwsh
    steps:
      - name: Checkout main
        uses: actions/checkout@v4
        with:
          token: ${{ secrets.GH_PAT }}

      - name: Terraform Init
        run: terraform init

      - name: Terraform Apply
        run: terraform apply -auto-approve

      - name: Commit updated state to main
        run: |
          git config user.name "github-actions[bot]"
          git config user.email "41898282+github-actions[bot]@users.noreply.github.com"
          git add terraform.tfstate
          if (git diff --staged --quiet) {
            Write-Host "No state changes to commit."
          } else {
            git commit -m "chore: update terraform.tfstate [skip ci]"
            git push "https://x-access-token:${{ secrets.GH_PAT }}@github.com/${{ github.repository }}.git" HEAD:main
          }
```

---

### Step 7: End-to-End Workflow & Collaborator Testing

1. **Create a feature branch and open a PR:**

   ```powershell
   git checkout -b feat/initial-infra
   git add .
   git commit -m "feat: add Floci Terraform config and CI/CD workflow"
   git push -u origin feat/initial-infra
   ```
2. **Review** `terraform-plan`**:** Open a Pull Request to `main` on GitHub. Confirm `terraform-plan` runs on your self-hosted runner and inspect the plan output in the workflow run's **Summary** tab (which reads from `$env:GITHUB_STEP_SUMMARY`).
3. **Approve and merge:** Once approved, merge the PR into `main`. `terraform-apply` runs on your runner, creates the EC2 instance in Floci, updates `terraform.tfstate` inside the runner workspace, and pushes `terraform.tfstate` back to `main`.
4. **Sync local workspace:**

   ```powershell
   git checkout main
   git pull origin main
   terraform state list
   ```
5. **Collaborator test (**`@KD2Code`**):** Have your collaborator pull `main`, create a branch adding a second EC2 instance, and open a PR. Because `terraform.tfstate` is tracked in `main`, `terraform-plan` recognizes the existing instance and plans to add only the new instance.

---

## Helpful Notes & Next Steps

- **SSH into Floci EC2 instances:** Floci emulates AWS APIs rather than running live virtual machine hypervisors with SSH daemons; use the AWS CLI against `http://localhost:4566` to inspect simulated resources, or test real SSH on a live AWS EC2 instance / VM.
- **Terraform Enterprise / HCP Terraform** `runs-on:`**:** When delegating execution to Terraform Enterprise or HCP Terraform, GitHub Actions often uses a runner such as `ubuntu-latest` (or an enterprise runner) to trigger remote runs, whereas keeping a self-hosted runner is useful when the GitHub Actions job itself needs direct network access to local/private endpoints like Floci.
- **Policy as Code:** For free policy enforcement in pull requests, export a JSON plan (`terraform show -json tfplan > tfplan.json`) and evaluate rules using tools such as **Conftest (OPA)** or **Checkov** (or test policies locally with the Sentinel CLI).

---

## Contributors

- **Nikhil Tamhankar** — [Github](https://github.com/theepicnik) * [Email](mailto:iamnik.mailme@gmail.com)
- **Kalidas Chavan** — [Github](https://github.com/KD2Code) * [Email](mailto:chavank.sup@gmail.com)