#!/bin/bash

# Credit Enforcement Platform - Kubernetes Deployment Script
# This script deploys the complete microservices platform to Kubernetes

set -e  # Exit on error

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
NAMESPACE="credit-enforcement"
DOCKER_REGISTRY="${DOCKER_REGISTRY:-YOUR_DOCKER_REGISTRY}"
IMAGE_TAG="${IMAGE_TAG:-latest}"

echo -e "${BLUE}============================================${NC}"
echo -e "${BLUE}Credit Enforcement Platform - K8s Deployment${NC}"
echo -e "${BLUE}============================================${NC}"

# Function to print colored messages
print_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Check if kubectl is installed
if ! command -v kubectl &> /dev/null; then
    print_error "kubectl is not installed. Please install kubectl first."
    exit 1
fi

# Check if connected to a Kubernetes cluster
if ! kubectl cluster-info &> /dev/null; then
    print_error "Not connected to any Kubernetes cluster. Please configure kubectl."
    exit 1
fi

print_success "Connected to Kubernetes cluster"

# Step 1: Create namespace
print_info "Creating namespace: $NAMESPACE"
kubectl apply -f 01-namespace.yaml
print_success "Namespace created"

# Step 2: Update secrets with actual values (prompt user)
print_warning "IMPORTANT: Update k8s/03-secrets.yaml with actual credentials before deployment!"
read -p "Have you updated the secrets file with production values? (yes/no): " secrets_updated
if [[ "$secrets_updated" != "yes" ]]; then
    print_error "Please update k8s/03-secrets.yaml with production values and re-run this script."
    exit 1
fi

# Step 3: Apply ConfigMap and Secrets
print_info "Applying ConfigMap and Secrets"
kubectl apply -f 02-configmap.yaml
kubectl apply -f 03-secrets.yaml
print_success "ConfigMap and Secrets applied"

# Step 4: Deploy PostgreSQL
print_info "Deploying PostgreSQL database"
kubectl apply -f 04-postgres-statefulset.yaml
print_info "Waiting for PostgreSQL to be ready (this may take a few minutes)..."
kubectl wait --for=condition=ready pod -l app=postgres -n $NAMESPACE --timeout=300s
print_success "PostgreSQL is ready"

# Step 5: Deploy Redis
print_info "Deploying Redis cache"
kubectl apply -f 05-redis-deployment.yaml
print_info "Waiting for Redis to be ready..."
kubectl wait --for=condition=ready pod -l app=redis -n $NAMESPACE --timeout=180s
print_success "Redis is ready"

# Step 6: Deploy Eureka Server
print_info "Deploying Eureka Server (Service Discovery)"
kubectl apply -f 06-eureka-server.yaml
print_info "Waiting for Eureka Server to be ready..."
kubectl wait --for=condition=ready pod -l app=eureka-server -n $NAMESPACE --timeout=300s
print_success "Eureka Server is ready"

# Step 7: Deploy Microservices
print_info "Deploying microservices..."

services=(
    "07-access-management-service.yaml"
    "08-master-data-service.yaml"
    "09-case-sourcing-service.yaml"
    "10-allocation-reallocation-service.yaml"
    "11-communication-service.yaml"
)

for service in "${services[@]}"; do
    service_name=$(basename "$service" .yaml)
    print_info "Deploying $service_name"
    kubectl apply -f "$service"
done

print_info "Waiting for microservices to be ready (this may take several minutes)..."
sleep 30

# Wait for each service to be ready
kubectl wait --for=condition=ready pod -l app=access-management-service -n $NAMESPACE --timeout=300s || print_warning "Access Management Service might not be ready yet"
kubectl wait --for=condition=ready pod -l app=master-data-service -n $NAMESPACE --timeout=300s || print_warning "Master Data Service might not be ready yet"
kubectl wait --for=condition=ready pod -l app=case-sourcing-service -n $NAMESPACE --timeout=300s || print_warning "Case Sourcing Service might not be ready yet"
kubectl wait --for=condition=ready pod -l app=allocation-reallocation-service -n $NAMESPACE --timeout=300s || print_warning "Allocation Reallocation Service might not be ready yet"
kubectl wait --for=condition=ready pod -l app=communication-service -n $NAMESPACE --timeout=300s || print_warning "Communication Service might not be ready yet"

print_success "Microservices deployed"

# Step 8: Deploy API Gateway
print_info "Deploying API Gateway"
kubectl apply -f 12-api-gateway.yaml
print_info "Waiting for API Gateway to be ready..."
kubectl wait --for=condition=ready pod -l app=api-gateway -n $NAMESPACE --timeout=300s
print_success "API Gateway is ready"

# Step 9: Deploy Ingress (optional)
read -p "Do you want to deploy the Ingress controller? (yes/no): " deploy_ingress
if [[ "$deploy_ingress" == "yes" ]]; then
    print_info "Deploying Ingress"
    kubectl apply -f 13-ingress.yaml
    print_success "Ingress deployed"
fi

# Step 10: Display deployment status
echo ""
print_info "Deployment Status:"
echo "===================="
kubectl get all -n $NAMESPACE

echo ""
print_info "Service Endpoints:"
echo "===================="
kubectl get svc -n $NAMESPACE

# Step 11: Get API Gateway external IP/URL
echo ""
print_info "Getting API Gateway access URL..."
if [[ "$deploy_ingress" == "yes" ]]; then
    print_info "Access via Ingress: Check your domain configuration"
    kubectl get ingress -n $NAMESPACE
else
    print_info "Getting LoadBalancer/NodePort details:"
    kubectl get svc api-gateway -n $NAMESPACE
fi

echo ""
print_success "Deployment completed successfully!"
echo ""
print_info "Next Steps:"
echo "1. Update DNS records to point to the API Gateway external IP (if using Ingress)"
echo "2. Configure SSL/TLS certificates (if using HTTPS)"
echo "3. Update CORS_ALLOWED_ORIGINS in ConfigMap if needed"
echo "4. Monitor pod logs: kubectl logs -f <pod-name> -n $NAMESPACE"
echo "5. Access Eureka Dashboard: kubectl port-forward svc/eureka-server 8761:8761 -n $NAMESPACE"
echo ""
print_info "Useful commands:"
echo "  - View logs: kubectl logs -f deployment/<service-name> -n $NAMESPACE"
echo "  - Scale deployment: kubectl scale deployment <service-name> --replicas=3 -n $NAMESPACE"
echo "  - Delete deployment: kubectl delete namespace $NAMESPACE"
echo ""
