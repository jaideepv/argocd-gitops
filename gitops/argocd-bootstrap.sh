#!/bin/bash
# =============================================================================
# ArgoCD Bootstrap Script
# =============================================================================
# This script installs ArgoCD on a kind or minikube cluster and deploys
# the sample application using GitOps principles.
#
# Usage:
#   ./argocd-bootstrap.sh
#   ./argocd-bootstrap.sh --install-app-only  # Skip ArgoCD installation
#
# Requirements:
#   - kubectl
#   - kind or minikube (running)
#   - helm (optional, for advanced setups)
# =============================================================================

set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
ARGOCD_NAMESPACE="argocd"
ARGOCD_ADMIN_PASSWORD="admin"
APP_NAME="myapp"
APP_NAMESPACE="default"
REPO_URL="https://github.com/YOUR_USERNAME/YOUR_REPO.git"
# For local testing, use your local repo path:
# REPO_URL="file://$(pwd)/.."

# Functions
log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

check_prerequisites() {
    log_info "Checking prerequisites..."

    # Check kubectl
    if ! command -v kubectl &> /dev/null; then
        log_error "kubectl not found. Please install kubectl first."
        exit 1
    fi

    # Check cluster connectivity
    if ! kubectl cluster-info &> /dev/null; then
        log_error "Cannot connect to Kubernetes cluster. Please ensure kind/minikube is running."
        exit 1
    fi

    # Check for kind or minikube
    CLUSTER_PROVIDER=""
    if command -v kind &> /dev/null && kubectl cluster-info | grep -q "kind"; then
        CLUSTER_PROVIDER="kind"
    elif command -v minikube &> /dev/null && kubectl cluster-info | grep -q "minikube"; then
        CLUSTER_PROVIDER="minikube"
    else
        log_warning "Could not detect cluster provider. Assuming Kubernetes is accessible."
        CLUSTER_PROVIDER="unknown"
    fi

    log_success "Prerequisites check passed (Provider: ${CLUSTER_PROVIDER})"
}

install_argocd() {
    log_info "Installing ArgoCD..."

    # Create argocd namespace
    kubectl create namespace "${ARGOCD_NAMESPACE}" --dry-run=client -o yaml | kubectl apply -f -

    # Install ArgoCD (without HA for simplicity)
    kubectl apply -n "${ARGOCD_NAMESPACE}" -f \
        https://raw.githubusercontent.com/argoproj/argo-cd/stable/notifications_manifests/install.yaml || true

    kubectl apply -n "${ARGOCD_NAMESPACE}" -f \
        https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml

    log_info "Waiting for ArgoCD to be ready..."
    kubectl wait --namespace "${ARGOCD_NAMESPACE}" \
        --for=condition=ready pod \
        --selector=app.kubernetes.io/name=argocd-server \
        --timeout=300s || true

    log_success "ArgoCD installed"
}

get_argocd_admin_password() {
    kubectl -n "${ARGOCD_NAMESPACE}" get secret argocd-initial-admin-secret \
        -o jsonpath="{.data.password}" 2>/dev/null | base64 -d || echo "${ARGOCD_ADMIN_PASSWORD}"
}

patch_argocd_server_service() {
    log_info "Patching ArgoCD server service to NodePort..."
    kubectl patch svc argocd-server -n "${ARGOCD_NAMESPACE}" \
        -p '{"spec":{"type":"NodePort"}}' || true
}

deploy_app_manifests() {
    log_info "Deploying application manifests..."

    # Apply ConfigMap
    kubectl apply -f ./app/configmap.yaml

    # Apply Deployment
    kubectl apply -f ./app/deployment.yaml

    # Apply Service
    kubectl apply -f ./app/service.yaml

    log_success "Application manifests deployed"
}

create_app_manifest() {
    log_info "Creating ArgoCD Application manifest..."

    cat > ./gitops/application.yaml <<EOF
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: ${APP_NAME}
  namespace: ${ARGOCD_NAMESPACE}
  labels:
    app: ${APP_NAME}
spec:
  project: default
  source:
    repoURL: ${REPO_URL}
    targetRevision: HEAD
    path: 5-gitops-argocd/app
  destination:
    server: https://kubernetes.default.svc
    namespace: ${APP_NAMESPACE}
  syncPolicy:
    syncOptions:
      - CreateNamespace=true
    automated:
      selfHeal: true
      prune: true
    retry:
      limit: 5
      backoff:
        duration: 5s
        factor: 2
        maxDuration: 3m
  ignoreDifferences:
    - group: apps
      kind: Deployment
      jsonPointers:
        - /spec/replicas
  revisionHistoryLimit: 3
EOF

    log_success "ArgoCD Application manifest created"
}

create_app_in_argocd() {
    log_info "Creating application in ArgoCD..."

    # Wait for ArgoCD server to be ready
    log_info "Waiting for ArgoCD server to be ready..."
    kubectl wait --namespace "${ARGOCD_NAMESPACE}" \
        --for=condition=ready pod \
        --selector=app.kubernetes.io/name=argocd-server \
        --timeout=180s || true

    # Get ArgoCD server pod name
    ARGOCD_SERVER_POD=$(kubectl get pods -n "${ARGOCD_NAMESPACE}" -l app.kubernetes.io/name=argocd-server -o jsonpath='{.items[0].metadata.name}' || echo "")

    if [ -z "${ARGOCD_SERVER_POD}" ]; then
        log_warning "ArgoCD server pod not found. Application manifest created but not registered."
        log_warning "You can register manually using the ArgoCD UI or CLI."
        return
    fi

    # Create application using argocd CLI in pod
    kubectl exec -n "${ARGOCD_NAMESPACE}" "${ARGOCD_SERVER_POD}" -- argocd app create "${APP_NAME}" \
        --repo "${REPO_URL}" \
        --path "5-gitops-argocd/app" \
        --dest-server "https://kubernetes.default.svc" \
        --dest-namespace "${APP_NAMESPACE}" \
        --sync-policy "automated" \
        --self-heal \
        --prune \
        2>/dev/null || log_warning "Could not create app via CLI. Please create manually via UI."

    log_success "Application created in ArgoCD"
}

print_access_info() {
    local argocd_password
    argocd_password=$(get_argocd_admin_password)

    echo ""
    echo "============================================================================="
    echo "                         GitOps Setup Complete!"
    echo "============================================================================="
    echo ""
    echo -e "${GREEN}ArgoCD UI:${NC}"
    echo "  NodePort: kubectl get svc -n ${ARGOCD_NAMESPACE} argocd-server -o jsonpath='{.spec.ports[0].nodePort}'"
    echo ""
    echo -e "${GREEN}Credentials:${NC}"
    echo "  Username: admin"
    echo "  Password: ${argocd_password}"
    echo ""
    echo -e "${GREEN}Port Forward (alternative):${NC}"
    echo "  kubectl port-forward -n ${ARGOCD_NAMESPACE} svc/argocd-server 8080:443"
    echo "  Then open: https://localhost:8080"
    echo ""
    echo -e "${GREEN}Application:${NC}"
    echo "  kubectl get app ${APP_NAME} -n ${ARGOCD_NAMESPACE}"
    echo "  kubectl get pods -l app=${APP_NAME}"
    echo ""
    echo -e "${GREEN}Access Application:${NC}"
    echo "  kubectl get svc myapp-service"
    echo "  Minikube: minikube service myapp-service"
    echo "  Kind: kubectl port-forward svc/myapp-service 8080:80"
    echo ""
    echo "============================================================================="
    echo -e "${YELLOW}Next Steps:${NC}"
    echo "  1. Open ArgoCD UI and login"
    echo "  2. Verify application is synced"
    echo "  3. Make a change to app/deployment.yaml (e.g., replicas: 3)"
    echo "  4. Commit and push: git add . && git commit -m 'Update replicas'"
    echo "  5. Watch ArgoCD auto-sync the change!"
    echo "============================================================================="
    echo ""
}

main() {
    echo ""
    echo "============================================================================="
    echo "               ArgoCD GitOps Bootstrap Script"
    echo "============================================================================="
    echo ""

    # Check if --install-app-only flag is passed
    INSTALL_APP_ONLY=false
    if [[ "${1:-}" == "--install-app-only" ]]; then
        INSTALL_APP_ONLY=true
        log_warning "Skipping ArgoCD installation (--install-app-only mode)"
    fi

    # Check prerequisites
    check_prerequisites

    # Install ArgoCD if not skipping
    if [ "${INSTALL_APP_ONLY}" = false ]; then
        install_argocd
        patch_argocd_server_service
    fi

    # Deploy application manifests to cluster
    deploy_app_manifests

    # Create or update ArgoCD Application
    create_app_manifest

    # Register app with ArgoCD
    if [ "${INSTALL_APP_ONLY}" = false ]; then
        create_app_in_argocd
    fi

    # Print access information
    print_access_info

    log_success "Done!"
}

# Run main function
main "$@"
