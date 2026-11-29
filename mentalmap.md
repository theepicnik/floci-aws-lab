```mermaid
flowchart TB
    subgraph GH["GitHub Repository (floci-aws-lab / main)"]
        CODE[".tf files & CODEOWNERS"]
        WF[".github/workflows/terraform.yml"]
        STATE["terraform.tfstate (on main)"]
        RULES["protect-main Ruleset (PR + Check + Approval)"]
    end

    subgraph GHA["GitHub Actions Orchestration"]
        PR_TRIG["PR Event -> terraform-plan"]
        PUSH_TRIG["Merge to main -> terraform-apply (uses GH_PAT)"]
    end

    subgraph WIN["Windows PC (NIKHIL-PC)"]
        RUNNER["Self-Hosted Runner (C:/actions-runner/_work/...)"]
        FLOCI["Floci Emulator (http://localhost:4566)"]
        LOCAL["Local VS Code Folder (D:/Labs/floci-aws-lab)"]
    end

    CODE --> PR_TRIG
    WF --> PR_TRIG
    WF --> PUSH_TRIG
    RULES -. "enforces checks & reviews" .-> PUSH_TRIG

    PR_TRIG --> RUNNER
    PUSH_TRIG --> RUNNER

    RUNNER <-->|"init / validate / plan / apply"| FLOCI
    RUNNER -->|"commit & push state via GH_PAT + bypass"| STATE
    STATE -->|"next PR reads latest state"| PR_TRIG
    LOCAL -->|"push branches / git pull main"| GH
```