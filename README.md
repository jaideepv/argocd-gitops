# GitOps with ArgoCD

A complete GitOps demonstration using ArgoCD for declarative Kubernetes deployments.

## What is GitOps?

GitOps is a modern operational framework that takes DevOps best practices (like version control, collaboration, and compliance) and applies them to infrastructure automation and Kubernetes deployment.

### Core Principles

1. **Declarative Configuration**: All infrastructure and applications are declared in code (YAML)
2. **Version Control**: Everything lives in Git - you have a single source of truth
3. **Automatic Synchronization**: ArgoCD automatically syncs the cluster state to match Git
4. **Pull Requests**: Changes go through review just like application code

### Benefits

- **Auditability**: Complete history of who changed what and when
- **Reproducibility**: Any environment can be recreated from Git
- **Security**: Secrets managed through external secrets operators
- **Speed**: Faster deployments with automatic synchronization
- **Rollback**: Easy revert to previous states

## Architecture Diagram

```
┌─────────────────────────────────────────────────────────────────────────┐
│                           GitOps Workflow                                │
│                                                                          │
│  ┌────────────────────────────────────────────────────────────────────┐ │
│  │                         Git Repository                              │ │
│  │                                                                     │ │
│  │   ┌──────────────────────────────────────────────────────────┐   │ │
│  │   │  5-gitops-argocd/                                          │   │ │
│  │   │                                                             │   │ │
│  │   │   ├── app/                    # Application manifests       │   │ │
│  │   │   │   ├── deployment.yaml    # Deployment config           │   │ │
│  │   │   │   ├── service.yaml       # Service config              │   │ │
│  │   │   │   └── configmap.yaml     # ConfigMap                    │   │ │
│  │   │   │                                                         │   │ │
│  │   │   └── gitops/                  # GitOps configuration       │   │ │
│  │   │       ├── application.yaml    # ArgoCD Application CRD    │   │ │
│  │   │       └── argocd-bootstrap.sh  # Installation script        │   │ │
│  │   │                                                         │   │ │
│  │   └──────────────────────────────────────────────────────────┘   │ │
│  └────────────────────────────────────────────────────────────────────┘ │
│                                    │                                      │
│                                    │ Git Push / Pull                      │
│                                    ▼                                      │
│  ┌────────────────────────────────────────────────────────────────────┐ │
│  │                        ArgoCD Controller                            │ │
│  │                                                                     │ │
│  │   ┌─────────────┐    ┌─────────────┐    ┌─────────────┐          │ │
│  │   │  API Server │◀───│  Controller │───▶│   Redis     │          │ │
│  │   │   (UI/CLI)  │    │  (Sync)     │    │  (Cache)    │          │ │
│  │   └─────────────┘    └──────┬──────┘    └─────────────┘          │ │
│  │                              │                                     │ │
│  │                   watches    │    reconciles                      │ │
│  │                   for        │    cluster                         │ │
│  │                   changes    │    state                            │ │
│  └──────────────────────────────┼────────────────────────────────────┘ │
│                                 │                                        │
│                                 ▼                                        │
│  ┌────────────────────────────────────────────────────────────────────┐ │
│  │                      Kubernetes Cluster                              │ │
│  │                                                                     │ │
│  │   ┌─────────────────────────────────────────────────────────────┐ │ │
│  │   │                      myapp Deployment                         │ │ │
│  │   │   ┌─────────────┐  ┌─────────────┐                           │ │ │
│  │   │   │   myapp-1   │  │   myapp-2   │  ← 2 replicas            │ │ │
│  │   │   │   (Pod)     │  │   (Pod)     │                           │ │ │
│  │   │   └─────────────┘  └─────────────┘                           │ │ │
│  │   └─────────────────────────────────────────────────────────────┘ │ │
│  │                                                                     │ │
│  │   ┌─────────────┐  ┌─────────────┐  ┌─────────────┐             │ │
│  │   │   Service   │  │ ConfigMap   │  │   Ingress   │             │ │
│  │   └─────────────┘  └─────────────┘  └─────────────┘             │ │
│  │                                                                     │ │
│  └─────────────────────────────────────────────────────────────────────┘ │
└─────────────────────────────────────────────────────────────────────────┘
```

## Tech Stack

![ArgoCD](https://img.shields.io/badge/ArgoCD-EF7B4D?style=for-the-badge&logo=argo&logoColor=white)
![Kubernetes](https://img.shields.io/badge/Kubernetes-326CE5?style=for-the-badge&logo=kubernetes&logoColor=white)
![GitOps](https://img.shields.io/badge/GitOps-FF6B6B?style=for-the-badge&logo=git&logoColor=white)
![GitHub Actions](https://img.shields.io/badge/GitHub%20Actions-CI%2FCD-2088FF?style=for-the-badge&logo=github-actions)
![Helm](https://img.shields.io/badge/Helm-0F1689?style=for-the-badge&logo=helm&logoColor=white)
![Kustomize](https://img.shields.io/badge/Kustomize-1A1A1A?style=for-the-badge&logo=kustomize&logoColor=white)

## Step-by-Step GitOps Walkthrough

### How ArgoCD Works

```
1. DEVELOPER                    2. GIT REPOSITORY                    3. ARGOCD
   Push code ─────────────────▶   Manifests updated ──────────────▶ Detects
                                                                          diff
                                                                             │
                                                                             ▼
4. KUBERNETES                                      5. CLUSTER STATE
   ◀─────────────────────────────────────────────   Updated to match
                                                       desired state
```

### Day 1: Initial Setup

```bash
# 1. Create your repository on GitHub
# 2. Clone and add manifests:
git clone https://github.com/YOUR_USERNAME/YOUR_REPO.git
cd YOUR_REPO

# 3. Add application YAML files to app/ directory
# 4. Add ArgoCD Application CRD to gitops/ directory

# 5. Bootstrap ArgoCD
./gitops/argocd-bootstrap.sh
```

### Day 2: Making Changes

```bash
# OLD WAY: kubectl apply directly
kubectl set image deployment/myapp myapp=nginx:1.21
# Problem: No history, easy to misconfigure

# NEW WAY (GitOps): Update Git
# Edit app/deployment.yaml
git add app/deployment.yaml
git commit -m "Update nginx to 1.21"
git push origin main
# ArgoCD automatically syncs within 3 minutes
```

### Day 3: Rollback

```bash
# Problem: Deployment broken
# Solution: Revert Git commit
git revert HEAD
git push origin main
# ArgoCD detects change and syncs previous state
```

## How to Set Up

### Prerequisites

- **kubectl** configured with cluster access
- **kind** or **minikube** (for local development)
- **Git** repository (GitHub, GitLab, or Gitea)

### Option 1: Local with Kind

```bash
# Create kind cluster
kind create cluster --name gitops-demo

# Run bootstrap script
cd 5-gitops-argocd
./gitops/argocd-bootstrap.sh

# Access ArgoCD UI
kubectl port-forward -n argocd svc/argocd-server 8080:443
# Open: https://localhost:8080
# Login: admin / (password from bootstrap output)
```

### Option 2: Minikube

```bash
# Start minikube
minikube start

# Run bootstrap
cd 5-gitops-argocd
./gitops/argocd-bootstrap.sh

# Access ArgoCD
minikube service -n argocd argocd-server
```

### Option 3: GitHub Codespaces

```bash
# Fork this repo
# Click "Codespace"
# Run bootstrap script
./gitops/argocd-bootstrap.sh
```

## How to Deploy for FREE

### Free Kubernetes Clusters

| Provider | Free Tier |
|----------|-----------|
| k3s (Raspberry Pi) | Free forever |
| kind (local) | Free forever |
| minikube (local) | Free forever |
| GitHub Codespaces | 120 core-hours/month |
| AWS EKS | 50 hours/month free |
| GKE | $75 credit/month |

### Recommended: Kind + GitHub Codespaces

```bash
# 1. Go to github.com
# 2. Fork this repository
# 3. Click "Code" → "Codespaces" → "Create codespace"
# 4. Run:
kind create cluster
./gitops/argocd-bootstrap.sh
```

## What This Demonstrates to Recruiters

### Technical Skills Validated

```
GitOps Principles      ████████████████████  Expert
ArgoCD                  ████████████████████  Expert
Kubernetes Deployment   ████████████████████  Expert
CI/CD Automation        ████████████████████  Expert
Infrastructure as Code ████████████████████  Expert
Git Workflow            ████████████████████  Expert
Rollback Strategies     ████████████████░░░░  Intermediate
Multi-Environment       ████████████████░░░░  Intermediate
```

### Key GitOps Concepts Demonstrated

1. **Declarative Applications**: Application state defined in YAML
2. **Automated Sync**: ArgoCD continuously reconciles cluster state
3. **Self-Healing**: Automatic rollback on drift detection
4. **Git as Source of Truth**: Single authoritative source for deployments
5. **Pull vs Push**: GitOps uses pull-based deployment (more secure)

### Common Interview Topics

- "What is GitOps and how does it differ from traditional CI/CD?"
- "How would you handle secrets in a GitOps workflow?"
- "Explain the difference between push and pull-based CD"
- "How do you roll back a deployment in GitOps?"
- "Design a GitOps workflow for multiple environments (dev/staging/prod)"

## Application Structure

```
5-gitops-argocd/
├── app/
│   ├── deployment.yaml      # Kubernetes Deployment
│   ├── service.yaml         # Kubernetes Service
│   └── configmap.yaml       # Application Config
├── gitops/
│   ├── application.yaml     # ArgoCD Application CRD
│   └── argocd-bootstrap.sh  # Installation script
└── README.md
```

## ArgoCD Features Used

| Feature | Description |
|---------|-------------|
| Automated Sync | Automatically syncs when Git changes |
| Self-Heal | Reverts unauthorized cluster changes |
| Prune | Removes resources deleted from Git |
| Diff | Shows difference between Git and cluster |
| Rollback | One-click rollback to previous versions |
| Multi-Cluster | Can manage multiple clusters |
| SSO/ RBAC | Enterprise authentication and authorization |

## Troubleshooting

### Application Out of Sync

```bash
# Check application status
kubectl get application myapp -n argocd

# View sync status details
argocd app get myapp

# Force sync
argocd app sync myapp
```

### ArgoCD Can't Reach Repository

```bash
# Add repository credentials
argocd repo add https://github.com/YOUR_USERNAME/YOUR_REPO.git --username YOUR_USER --password YOUR_TOKEN
```

### Cluster Sync Errors

```bash
# View ArgoCD server logs
kubectl logs -n argocd -l app.kubernetes.io/name=argocd-server

# View application events
kubectl describe application myapp -n argocd
```

## License

MIT License - See LICENSE file for details.
