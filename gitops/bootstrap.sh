#!/bin/bash
set -e

echo "=== GitOps ArgoCD Bootstrap Script ==="
echo ""

# Check prerequisites
command -v kubectl >/dev/null 2>&1 || { echo "kubectl is required but not installed. Aborting."; exit 1; }

# Get cluster info
echo "Cluster info:"
kubectl cluster-info
echo ""

# Install ArgoCD
echo "Step 1: Installing ArgoCD..."
kubectl create namespace argocd 2>/dev/null || true
kubectl apply -n argocd -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/notifications/install.yaml
kubectl apply -n argocd -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/crds/install.yaml
echo "✓ ArgoCD installed"
echo ""

# Wait for ArgoCD to be ready
echo "Step 2: Waiting for ArgoCD pods..."
kubectl wait --for=condition=ready pod -l app.kubernetes.io/name=argocd-server -n argocd --timeout=120s 2>/dev/null || true
kubectl get pods -n argocd
echo ""

# Get admin password
echo "Step 3: ArgoCD Admin Password:"
PASSWORD=$(kubectl get secret argocd-initial-admin-secret -n argocd -o jsonpath='{.data.password}' 2>/dev/null | base64 -d)
echo "Username: admin"
echo "Password: $PASSWORD"
echo ""

# Create Application
echo "Step 4: Creating GitOps Application..."
REPO_URL=$(git remote get-url origin 2>/dev/null || echo "https://github.com/YOUR_USERNAME/gitops-argocd-starter.git")
REPO_HOST=$(echo "$REPO_URL" | sed -E 's|.*github\.com/([^/]+)/([^/]+).*|\1/\2|')
if [[ "$REPO_URL" == *"YOUR_USERNAME"* ]]; then
    echo "⚠️  Please update 'YOUR_USERNAME' in gitops/application.yaml to your actual GitHub username"
    echo "    Then run: kubectl apply -f gitops/application.yaml"
else
    kubectl apply -f gitops/application.yaml
    echo "✓ Application created"
fi
echo ""

# Port forward
echo "Step 5: Port forwarding to ArgoCD UI..."
echo "Open: http://localhost:8080"
echo "Login with: admin / $PASSWORD"
echo ""
kubectl port-forward svc/argocd-server -n argocd 8080:443 &

echo "=== Bootstrap Complete ==="
echo ""
echo "Next steps:"
echo "1. Open http://localhost:8080"
echo "2. Login with admin / $PASSWORD"
echo "3. Check the 'gitops-app' application status"
echo "4. Make a change in app/deployment.yaml, push to Git, watch ArgoCD sync"
echo ""
echo "Press Ctrl+C to stop port forwarding"

# Wait forever (port forward runs in background)
wait
