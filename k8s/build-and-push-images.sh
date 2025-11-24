#!/bin/bash

# Credit Enforcement Platform - Docker Image Build and Push Script
# This script builds all microservice Docker images and pushes them to a registry

set -e  # Exit on error

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
DOCKER_REGISTRY="${DOCKER_REGISTRY:-YOUR_DOCKER_REGISTRY}"
IMAGE_TAG="${IMAGE_TAG:-latest}"
PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

echo -e "${BLUE}============================================${NC}"
echo -e "${BLUE}Credit Enforcement Platform - Image Builder${NC}"
echo -e "${BLUE}============================================${NC}"

# Function to print colored messages
print_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Check if Docker is installed
if ! command -v docker &> /dev/null; then
    print_error "Docker is not installed. Please install Docker first."
    exit 1
fi

# Verify Docker registry is set
if [[ "$DOCKER_REGISTRY" == "YOUR_DOCKER_REGISTRY" ]]; then
    print_error "Please set DOCKER_REGISTRY environment variable"
    echo "Example: export DOCKER_REGISTRY=myregistry.azurecr.io/credit-enforcement"
    exit 1
fi

print_info "Docker Registry: $DOCKER_REGISTRY"
print_info "Image Tag: $IMAGE_TAG"
print_info "Project Root: $PROJECT_ROOT"

# Array of services to build
services=(
    "eureka-server"
    "api-gateway"
    "access-management-service"
    "master-data-service"
    "case-sourcing-service"
    "allocation-reallocation-service"
    "communication-service"
)

# Build and push each service
for service in "${services[@]}"; do
    print_info "Building $service..."

    docker build \
        --build-arg SERVICE_NAME=$service \
        -t $DOCKER_REGISTRY/$service:$IMAGE_TAG \
        -t $DOCKER_REGISTRY/$service:latest \
        -f "$PROJECT_ROOT/Dockerfile" \
        "$PROJECT_ROOT"

    print_success "$service built successfully"

    print_info "Pushing $service to registry..."
    docker push $DOCKER_REGISTRY/$service:$IMAGE_TAG
    docker push $DOCKER_REGISTRY/$service:latest
    print_success "$service pushed successfully"

    echo ""
done

print_success "All images built and pushed successfully!"
echo ""
print_info "Built images:"
for service in "${services[@]}"; do
    echo "  - $DOCKER_REGISTRY/$service:$IMAGE_TAG"
done
echo ""
print_info "Next steps:"
echo "1. Update k8s/*.yaml files to reference your registry: $DOCKER_REGISTRY"
echo "2. Run ./k8s/deploy.sh to deploy to Kubernetes"
echo ""
