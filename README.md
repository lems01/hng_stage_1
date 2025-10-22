# 🚀 DevOps Intern Stage 1 Task — Automated Deployment Bash Script

## 📖 Project Overview
This project automates the deployment of a static website hosted in a Docker container running **Apache**. The container is built from a `Dockerfile` that downloads website files from Google Drive using **gdown**, unzips them into Apache’s web root, and serves them on port 80.

The deployment process also configures **Nginx** as a reverse proxy in front of the Docker container to ensure production-grade routing and load management.

---

## 🧩 Repository Structure
```
devops-stage1-deploy/
│
├── Dockerfile                # Apache + gdown-based website image
├── deploy.sh                 # Automated deployment script (interactive)
├── README.md                 # Project documentation
├── wix.zip                   # (Optional) Bundled website files
└── logs/                     # Deployment logs auto-created by script
    └── deploy_YYYYMMDD.log
```

---

## ⚙️ Features
- Fully automated deployment using a single `deploy.sh` script
- Builds and runs Docker container from a pre-defined `Dockerfile`
- Sets up **Nginx** as a reverse proxy for the running container
- Logs every deployment run to `/logs/`
- Tested on Ubuntu 20.04+ environments

---

## 🧠 Prerequisites
Before running the deployment script, ensure you have:
- Ubuntu 20.04 or higher
- Root or sudo privileges
- Internet access

If running on a clean VM, the script will automatically install:
- Docker & Docker Compose
- Nginx

---

## 🚀 Deployment Steps
1. **Clone this repository**
   ```bash
   git clone https://github.com/<your-username>/devops-stage1-deploy.git
   cd devops-stage1-deploy
   ```

2. **Make the script executable**
   ```bash
   chmod +x deploy.sh
   ```

3. **Run the deployment script**
   ```bash
   ./deploy.sh
   ```

4. **Follow the interactive prompts**
   - Choose between local or remote deployment
   - Specify ports if needed
   - Confirm Nginx proxy setup

5. **Access your website**
   Visit: `http://<your-server-ip>` or `http://localhost`

---

## 🐳 Dockerfile Overview
```dockerfile
FROM ubuntu:20.04
LABEL maintainer="lemuleoluwatosin@gmail.com"
ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && \
    apt-get install -y apache2 unzip python3-pip curl && \
    pip3 install gdown && \
    rm -rf /var/lib/apt/lists/*

WORKDIR /var/www/html
RUN gdown "https://drive.google.com/uc?id=1I-dT98YWe-hVguQxbQEKGTBnJwS8Xdhg" && \
    unzip wix.zip && \
    cp -rvf wix/* . && \
    rm -rf wix wix.zip

EXPOSE 80
CMD ["apachectl", "-D", "FOREGROUND"]
```

---

## 🌐 Nginx Reverse Proxy Configuration
After deployment, Nginx will proxy all incoming requests on port **80** to the Apache container.
Example configuration snippet:
```nginx
server {
    listen 80;
    server_name _;

    location / {
        proxy_pass http://localhost:8080;  # Docker container port mapping
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    }
}
```

---

## 🧾 Logging
All deployment actions and errors are logged automatically in the `logs/` directory:
```
logs/deploy_YYYYMMDD.log
```

---

## 💬 Author
**Peter Lemule**  
📧 [lemuleoluwatosin@gmail.com](mailto:lemuleoluwatosin@gmail.com)  
💼 [GitHub Profile](https://github.com/lems01)

---

## 🏁 Conclusion
This project demonstrates a real-world DevOps workflow combining **automation**, **containerization**, and **reverse proxy configuration** — all packaged in a single interactive Bash deployment process.

