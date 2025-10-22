#!/bin/bash

# ===============================================
# DevOps Intern Stage 1 — Automated Deployment Script
# Author: Peter Lemule
# ===============================================

# Exit on error
set -e

# Colors for output
GREEN="\033[0;32m"
RED="\033[0;31m"
YELLOW="\033[1;33m"
BLUE="\033[0;34m"
NC="\033[0m" # No Color

# Timestamp for logging
LOG_FILE="deploy_$(date +%Y%m%d_%H%M%S).log"

log() {
  echo -e "${BLUE}[*]${NC} $1" | tee -a "$LOG_FILE"
}
success() {
  echo -e "${GREEN}[✔]${NC} $1" | tee -a "$LOG_FILE"
}
error() {
  echo -e "${RED}[✖]${NC} $1" | tee -a "$LOG_FILE"
}
warn() {
  echo -e "${YELLOW}[!]${NC} $1" | tee -a "$LOG_FILE"
}

# Trap unexpected errors
trap 'error "An unexpected error occurred. Check $LOG_FILE for details."; exit 1' ERR

# ===============================================
# 1. Collect User Inputs
# ===============================================
echo -e "${YELLOW}--- DevOps Automated Deployment ---${NC}"
read -p "Enter Git Repository URL: " GIT_REPO
read -p "Enter Personal Access Token (PAT): " PAT
read -p "Enter branch name [default: main]: " BRANCH
BRANCH=${BRANCH:-main}

read -p "Enter Remote Server Username: " REMOTE_USER
read -p "Enter Remote Server IP Address: " REMOTE_IP
read -p "Enter SSH Key Path (e.g., ~/.ssh/id_rsa): " SSH_KEY
read -p "Enter Application Internal Port (e.g., 5000): " APP_PORT

# Validate inputs
if [[ -z "$GIT_REPO" || -z "$PAT" || -z "$REMOTE_USER" || -z "$REMOTE_IP" || -z "$SSH_KEY" || -z "$APP_PORT" ]]; then
  error "All fields are required."
  exit 1
fi

# Confirm before proceeding
echo -e "\n${YELLOW}Please confirm the details:${NC}"
echo "Repository: $GIT_REPO"
echo "Branch: $BRANCH"
echo "Remote Server: $REMOTE_USER@$REMOTE_IP"
echo "SSH Key: $SSH_KEY"
echo "App Port: $APP_PORT"
read -p "Proceed with deployment? (y/n): " CONFIRM
[[ "$CONFIRM" =~ ^[Yy]$ ]] || { warn "Deployment aborted."; exit 0; }

# ===============================================
# 2. Clone Repository
# ===============================================
REPO_NAME=$(basename -s .git "$GIT_REPO")

if [ -d "$REPO_NAME" ]; then
  log "Repository exists locally. Pulling latest changes..."
  cd "$REPO_NAME"
  git pull origin "$BRANCH" | tee -a ../"$LOG_FILE"
  cd ..
else
  log "Cloning repository..."
  git clone -b "$BRANCH" "https://${PAT}@${GIT_REPO#https://}" | tee -a "$LOG_FILE"
fi

cd "$REPO_NAME"

# Validate Dockerfile or docker-compose
if [[ -f "Dockerfile" ]]; then
  success "Dockerfile found."
elif [[ -f "docker-compose.yml" ]]; then
  success "docker-compose.yml found."
else
  error "No Dockerfile or docker-compose.yml found in the repository."
  exit 1
fi

# ===============================================
# 3. SSH Connection Validation
# ===============================================
log "Checking SSH connectivity..."
ssh -i "$SSH_KEY" -o BatchMode=yes -o ConnectTimeout=5 "$REMOTE_USER@$REMOTE_IP" "exit" || { error "SSH connection failed."; exit 1; }
success "SSH connection successful."

# ===============================================
# 4. Remote Environment Setup
# ===============================================
log "Preparing remote server environment..."
ssh -i "$SSH_KEY" "$REMOTE_USER@$REMOTE_IP" bash -s <<EOF
  set -e
  sudo apt-get update -y
  sudo apt-get install -y docker.io docker-compose nginx
  sudo systemctl enable docker nginx
  sudo systemctl start docker nginx
  sudo usermod -aG docker \$USER || true
EOF
success "Remote environment ready."

# ===============================================
# 5. Transfer Files
# ===============================================
log "Transferring project files to remote server..."
rsync -avz -e "ssh -i $SSH_KEY" ./ "$REMOTE_USER@$REMOTE_IP:/home/$REMOTE_USER/$REPO_NAME" | tee -a "$LOG_FILE"
success "Files transferred successfully."

# ===============================================
# 6. Deploy Application via Docker
# ===============================================
log "Deploying Docker container remotely..."
ssh -i "$SSH_KEY" "$REMOTE_USER@$REMOTE_IP" bash -s <<EOF
  cd /home/$REMOTE_USER/$REPO_NAME
  if [ -f docker-compose.yml ]; then
    docker-compose down || true
    docker-compose up -d --build
  else
    docker stop app_container || true
    docker rm app_container || true
    docker build -t app_image .
    docker run -d -p $APP_PORT:$APP_PORT --name app_container app_image
  fi
EOF
success "Application deployed successfully."

# ===============================================
# 7. Configure Nginx Reverse Proxy
# ===============================================
log "Configuring Nginx reverse proxy..."
PROXY_CONF="/etc/nginx/sites-available/$REPO_NAME"
ssh -i "$SSH_KEY" "$REMOTE_USER@$REMOTE_IP" bash -s <<EOF
  sudo bash -c 'cat > \$PROXY_CONF' <<NGINXCONF
server {
    listen 80;
    server_name _;

    location / {
        proxy_pass http://localhost:$APP_PORT;
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
    }
}
NGINXCONF
  sudo ln -sf \$PROXY_CONF /etc/nginx/sites-enabled/
  sudo nginx -t
  sudo systemctl reload nginx
EOF
success "Nginx reverse proxy configured."

# ===============================================
# 8. Validate Deployment
# ===============================================
log "Validating deployment..."
ssh -i "$SSH_KEY" "$REMOTE_USER@$REMOTE_IP" "curl -I http://localhost || true"
success "Deployment validation completed. Application should be accessible via server IP."

# ===============================================
# 9. Cleanup Option
# ===============================================
if [[ "$1" == "--cleanup" ]]; then
  log "Performing cleanup..."
  ssh -i "$SSH_KEY" "$REMOTE_USER@$REMOTE_IP" bash -s <<EOF
    cd /home/$REMOTE_USER/$REPO_NAME
    docker-compose down || docker stop app_container && docker rm app_container
    sudo rm -rf /home/$REMOTE_USER/$REPO_NAME
    sudo rm -f /etc/nginx/sites-available/$REPO_NAME /etc/nginx/sites-enabled/$REPO_NAME
    sudo systemctl reload nginx
EOF
  success "Cleanup completed."
fi

success "Deployment finished successfully! 🎉"
echo -e "${YELLOW}Check logs in: ${LOG_FILE}${NC}"

