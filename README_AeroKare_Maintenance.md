# AeroKare Maintenance — AI-Powered Aircraft Maintenance Intelligence Platform

AeroKare Maintenance is a full-stack AI application that analyzes aircraft telemetry and historical maintenance records, compares engineering signals with an aircraft maintenance manual, and generates structured maintenance guidance. The application includes a React dashboard, a FastAPI backend, containerized frontend and backend services, Kubernetes manifests, Terraform-managed AWS infrastructure, and a GitHub Actions deployment workflow.

> **Implementation note:** The supplied YouTube tutorial describes an Amazon Bedrock / Amazon Nova Pro implementation. The source code in this repository has since been changed: `backend/src/aircraft_maintenance/bedrock_maintenance_analyzer.py` currently uses the OpenAI Python SDK with an OpenAI-compatible **AI Credits** endpoint and the `gpt-4o-mini` model by default. This README documents the checked-in implementation, not the older Bedrock version described in parts of the transcript.

---

## Table of Contents

- [Project Overview](#project-overview)
- [Key Features](#key-features)
- [Application Workflow](#application-workflow)
- [Architecture](#architecture)
- [Technology Stack](#technology-stack)
- [Repository Structure](#repository-structure)
- [Engineering Analytics](#engineering-analytics)
- [AI Maintenance Analysis](#ai-maintenance-analysis)
- [API Reference](#api-reference)
- [Run Locally](#run-locally)
- [Docker](#docker)
- [Deploy to AWS EKS with Terraform](#deploy-to-aws-eks-with-terraform)
- [GitHub Actions CI/CD](#github-actions-cicd)
- [Kubernetes Deployment](#kubernetes-deployment)
- [Configuration Reference](#configuration-reference)
- [Security and Operational Notes](#security-and-operational-notes)
- [Limitations and Future Improvements](#limitations-and-future-improvements)

---

## Project Overview

Aircraft maintenance teams work with flight-cycle records, engine telemetry, sensor measurements, and maintenance documentation. Reviewing these inputs manually can make it harder to spot changes in operating conditions and prepare consistent maintenance actions.

AeroKare provides a dashboard-driven workflow for reviewing a landed flight:

1. Upload an aircraft maintenance Excel dataset.
2. Select the latest aircraft record and compare its sensor values with a recent historical window.
3. Review the calculated engineering metrics in the dashboard.
4. Generate an AI maintenance report using the analytics output and the maintenance manual bundled with the backend.
5. Review the generated health status, risk level, threshold observations, root-cause assessment, inspection checklist, maintenance actions, and work order.

The project is structured as two application services: a React frontend and a FastAPI backend. Both are containerized and deployed to Amazon EKS.

**Important:** This is an engineering-assistance demonstration project. Its generated analysis is not a certified aviation maintenance decision system and must not replace approved maintenance procedures, qualified engineering review, or regulatory requirements.

## Key Features

### Aircraft data ingestion
- Upload `.xlsx` or `.xls` aircraft maintenance data through the dashboard.
- Load, normalize, validate, and sort aircraft records in the backend.
- Identify available aircraft IDs and process the first aircraft found in the uploaded dataset.

### Historical engineering analytics
- Identify the latest flight-cycle record for an aircraft.
- Compare the latest record with a configurable historical window (10 previous records by default in the API).
- Calculate historical average, median, standard deviation, absolute change, percentage change, and trend direction.
- Analyze supported telemetry signals such as engine temperature, exhaust gas temperature, oil temperature, oil pressure, engine vibration, compressor pressure, fuel flow, hydraulic pressure, engine RPM, ambient temperature, humidity, risk score, and remaining useful life.

### AI-assisted maintenance report
- Extract text from the bundled PDF maintenance manual.
- Pass the engineering analytics and extracted manual text to the configured AI Credits model.
- Request a structured JSON report containing:
  - Aircraft health status and risk level
  - Flight-readiness decision
  - Threshold observations and manual references
  - Root-cause assessment and supporting evidence
  - Prioritized maintenance actions
  - Inspection checklist and acceptance criteria
  - AI confidence information and missing information
  - Generated work order, tasks, and required tools or parts

### Interactive React dashboard
- Backend connectivity status and upload workflow.
- Aircraft, engine, flight-cycle, risk, remaining-life, vibration, and sensor summary cards.
- Engine and system gauge visualizations.
- Historical engineering analytics presentation.
- AI recommendation panel with flight decision, violations, root cause, maintenance actions, inspection checklist, confidence, and work-order details.

### AWS deployment and automation
- Terraform provisions the VPC, subnets, ECR repository, EKS cluster, managed node group, and GitHub Actions OIDC access.
- Docker images package the frontend and backend separately.
- Kubernetes deploys the services into a dedicated namespace.
- The frontend is exposed through a Kubernetes `LoadBalancer` service.
- GitHub Actions builds and pushes both images and applies the Kubernetes manifests after a push to `main` or a manual workflow run.

---

## Application Workflow

```mermaid
flowchart TD
    A[Aircraft maintenance Excel file] --> B[React dashboard]
    B --> C[FastAPI backend]
    C --> D[Load and validate dataset]
    D --> E[Select aircraft and latest flight record]
    E --> F[Historical engineering analytics]
    F --> G[Structured analytics JSON]
    G --> H[AI maintenance analyzer]
    I[Bundled maintenance manual PDF] --> J[Extract PDF text]
    J --> H
    H --> K[AI Credits endpoint / GPT-4o-mini]
    K --> L[Structured maintenance report JSON]
    L --> B
    B --> M[Dashboard: risk, decision, actions and work order]
```

### Request sequence

1. The user uploads an Excel file from the React application.
2. React sends the file to `POST /aircraft/analytics`.
3. FastAPI temporarily stores the upload and runs `AircraftEngineeringAnalytics`.
4. The backend returns the latest record and historical statistics as JSON.
5. The user requests an AI maintenance recommendation.
6. FastAPI loads the maintenance PDF bundled under `backend/data/`, extracts its text, and combines it with the analytics JSON.
7. The configured AI Credits endpoint returns a JSON-formatted maintenance report.
8. React renders the report in the dashboard.

The maintenance PDF file selector is present in the frontend, but the current API does **not** upload that selected PDF. The backend uses the PDF bundled in `backend/data/AeroTech_ATX200_Maintenance_Manual.pdf`.

---

## Architecture

### Application architecture

| Component | Responsibility |
|---|---|
| React + Vite frontend | File selection, dashboard, analytics display, and AI report presentation |
| FastAPI backend | HTTP API, Excel processing, engineering analytics, PDF extraction, and AI orchestration |
| Pandas / OpenPyXL | Excel ingestion and statistical processing |
| pypdf | Text extraction from the bundled maintenance PDF |
| AI Credits endpoint | OpenAI-compatible model invocation; defaults to GPT-4o-mini |
| Nginx | Serves the built React application and reverse-proxies `/api/` requests to the backend |
| Docker | Builds independent frontend and backend container images |
| Amazon ECR | Stores the application container images |
| Amazon EKS | Runs the frontend and backend Kubernetes workloads |
| Terraform | Provisions AWS networking, ECR, EKS, and GitHub Actions IAM access |
| GitHub Actions | Builds, pushes, and deploys application images |

### AWS infrastructure architecture

```mermaid
flowchart TB
    GH[GitHub repository] -->|OIDC token| IAM[GitHub Actions IAM role]
    GH -->|GitHub Actions workflow| BUILD[Build frontend and backend images]
    IAM --> ECR[Amazon ECR]
    BUILD --> ECR
    TF[Terraform] --> VPC[VPC]
    TF --> ECR
    TF --> EKS[Amazon EKS cluster]
    VPC --> EKS
    ECR --> EKS
    subgraph AWS["AWS - ap-south-1"]
        VPC
        ECR
        EKS
        EKS --> NODES[Managed node group]
        NODES --> FE[Frontend Deployment]
        NODES --> BE[Backend Deployment]
        FE --> LB[Public LoadBalancer service]
        FE -->|Nginx /api proxy| BE
    end
    USER[Browser] --> LB
```

The Terraform configuration uses:
- AWS region: `ap-south-1` (Mumbai) by default.
- VPC CIDR: `10.0.0.0/16`.
- Two public and two private subnets across two available Availability Zones.
- A single NAT gateway.
- One ECR repository named `aircraft-management`.
- An EKS cluster named `aircraft-management-eks`.
- A managed node group using `m7i-flex.large`, with desired capacity 2 and minimum/maximum capacity of 1/2.
- A GitHub Actions IAM role trusted through GitHub's OIDC provider.

The frontend Kubernetes Service is `LoadBalancer` type. The backend Service is `ClusterIP` type and is reached internally through the frontend Nginx reverse proxy.

---

## Technology Stack

| Area | Technologies |
|---|---|
| Frontend | React 18, JavaScript, Vite, CSS |
| Backend | Python, FastAPI, Uvicorn |
| Data processing | Pandas, OpenPyXL |
| PDF processing | pypdf |
| LLM integration | OpenAI Python SDK, AI Credits API, GPT-4o-mini |
| Containerization | Docker |
| Container registry | Amazon ECR |
| Cloud platform | AWS |
| Infrastructure as Code | Terraform, AWS VPC and EKS Terraform modules |
| Orchestration | Kubernetes, Amazon EKS |
| Web server / reverse proxy | Nginx |
| CI/CD | GitHub Actions |
| Authentication for CI/CD | AWS IAM, GitHub OIDC |

---

## Repository Structure

```text
aircraft-eks-project-main/
├── .github/
│   └── workflows/
│       └── deploy.yml                 # GitHub Actions build and deployment workflow
│
├── backend/
│   ├── app.py                         # FastAPI application and API endpoints
│   ├── requirements.txt               # Python dependencies
│   ├── Dockerfile                     # Backend container image
│   ├── data/
│   │   ├── aircraft_maintenance_intelligence_dataset.xlsx
│   │   └── AeroTech_ATX200_Maintenance_Manual.pdf
│   └── src/
│       └── aircraft_maintenance/
│           ├── engineering_analytics.py
│           └── bedrock_maintenance_analyzer.py
│
├── frontend/
│   ├── src/
│   │   ├── api/
│   │   │   └── client.js              # Backend API client
│   │   ├── components/
│   │   │   └── PanelCard.jsx          # Reusable dashboard panel
│   │   ├── App.jsx                    # Main dashboard and workflow
│   │   ├── main.jsx                   # React entry point
│   │   └── styles.css                 # Dashboard styling
│   ├── index.html
│   ├── package.json
│   ├── package-lock.json
│   ├── vite.config.js
│   ├── nginx.conf                     # Static hosting and API reverse proxy
│   └── Dockerfile                     # Multi-stage frontend image
│
├── k8s/
│   ├── namespace.yaml
│   ├── backend-deployment.yaml
│   ├── backend-service.yaml
│   ├── frontend-deployment.yaml
│   └── frontend-service.yaml
│
├── terraform/
│   ├── main.tf                        # VPC, ECR, IAM/OIDC, and EKS resources
│   ├── variables.tf                  # Terraform input variables
│   ├── outputs.tf                    # Cluster, ECR, IAM role, and region outputs
│   └── terraform.tfvars.example      # Example GitHub repository inputs
│
├── AWS_DEPLOYMENT.md                 # Additional AWS deployment notes
└── README.md
```

---

## Engineering Analytics

The analytics implementation is in:

`backend/src/aircraft_maintenance/engineering_analytics.py`

The `AircraftEngineeringAnalytics` class performs deterministic data processing without making an LLM call.

### Processing stages

1. Read the selected Excel worksheet using Pandas.
2. Normalize column names and remove units from headers.
3. Validate the required `Aircraft_ID` and `Flight_Cycle` columns.
4. Convert flight cycles to numeric values, discard rows missing the required identifiers, and sort by aircraft and flight cycle.
5. Retrieve the latest flight record for the selected aircraft.
6. Retrieve the preceding historical records, excluding the latest record.
7. Calculate statistics for supported numeric sensor and condition fields.
8. Return a JSON-ready `EngineeringSummary`.

### Calculated metrics

For each supported signal, the module calculates:

- Latest value
- Historical average
- Historical median
- Historical standard deviation
- Change from historical average
- Percentage change from historical average
- Trend direction (`INCREASING`, `DECREASING`, or `STABLE`)

The default historical window used by the API is 10 previous records. The analytics class accepts a different `history_window` value when called directly.

---

## AI Maintenance Analysis

The AI implementation is in:

`backend/src/aircraft_maintenance/bedrock_maintenance_analyzer.py`

Despite the filename and the earlier tutorial's Bedrock explanation, the checked-in class currently uses the OpenAI Python SDK and an OpenAI-compatible AI Credits endpoint.

### Analysis process

1. Load the bundled maintenance manual PDF.
2. Extract text from its pages using `pypdf`.
3. Serialize the engineering analytics as JSON.
4. Build a prompt containing the analytics and extracted manual text.
5. Invoke the configured model using the chat completions API with JSON response formatting.
6. Parse the returned JSON into a Python dictionary.

The default model is `gpt-4o-mini`. The backend allows the model name to be overridden with `AI_CREDITS_MODEL`.

The requested report schema includes aircraft health and risk, flight decision, threshold violations, root cause, maintenance actions, inspection checklist, confidence information, and work-order details.

**Model output is AI-generated and must be independently validated before any real maintenance action.** The confidence score is model-reported, not a calibrated probability.

---

## API Reference

The FastAPI application is defined in `backend/app.py`.

| Method | Endpoint | Description |
|---|---|---|
| `GET` | `/` | Returns backend service status |
| `GET` | `/testing/health` | Health-check endpoint used by Kubernetes probes |
| `POST` | `/aircraft/analytics` | Accepts an Excel file and returns engineering analytics |
| `POST` | `/aircraft/maintenance-prediction` | Accepts analytics JSON and returns an AI maintenance report |

### Upload analytics

`POST /aircraft/analytics`

Send a multipart form request with the file field `excel_file`.

Example:

```bash
curl -X POST http://localhost:8000/aircraft/analytics \
  -F "excel_file=@backend/data/aircraft_maintenance_intelligence_dataset.xlsx"
```

The response contains the selected `aircraft_id` and a `summary` object with the latest record and historical analysis.

### Generate maintenance report

`POST /aircraft/maintenance-prediction`

Send the analytics response (or its summary object) as JSON.

Example:

```bash
curl -X POST http://localhost:8000/aircraft/maintenance-prediction \
  -H "Content-Type: application/json" \
  -d @analytics-response.json
```

The endpoint returns a `report` object containing the structured AI analysis.

Interactive API documentation is available at:

- Swagger UI: `http://localhost:8000/docs`
- OpenAPI schema: `http://localhost:8000/openapi.json`

---

## Run Locally

### Prerequisites

- Python 3.11 or later
- Node.js 20 or later and npm
- An AI Credits API key and OpenAI-compatible base URL
- Git

### 1. Clone the repository

```bash
git clone <YOUR_GITHUB_REPOSITORY_URL>
cd aircraft-eks-project-main
```

### 2. Configure and start the backend

```bash
cd backend

python -m venv .venv
```

Activate the virtual environment:

**Windows PowerShell**
```powershell
.venv\Scripts\Activate.ps1
```

**Linux / macOS**
```bash
source .venv/bin/activate
```

Install dependencies:

```bash
python -m pip install --upgrade pip
pip install -r requirements.txt
```

Set the AI configuration in your shell before starting the backend.

**Windows PowerShell**
```powershell
$env:AI_CREDITS_API_KEY="your-api-key"
$env:AI_CREDITS_BASE_URL="your-openai-compatible-base-url"
$env:AI_CREDITS_MODEL="gpt-4o-mini"
```

**Linux / macOS**
```bash
export AI_CREDITS_API_KEY="your-api-key"
export AI_CREDITS_BASE_URL="your-openai-compatible-base-url"
export AI_CREDITS_MODEL="gpt-4o-mini"
```

Start FastAPI:

```bash
uvicorn app:app --host 0.0.0.0 --port 8000 --reload
```

The backend is available at `http://localhost:8000`.

### 3. Start the frontend

Open another terminal:

```bash
cd frontend
npm ci
npm run dev
```

Vite prints the local development URL (normally `http://localhost:5173`).

The frontend API client defaults to `/api`. For local development, configure the Vite proxy in `frontend/vite.config.js` to forward `/api` to `http://localhost:8000`, or set `VITE_API_BASE_URL` to the backend URL and configure the backend CORS policy appropriately.

### 4. Use the application

1. Open the frontend in your browser.
2. Upload an aircraft maintenance Excel file.
3. Select **Generate Engineering Analytics**.
4. Review the aircraft metrics and historical comparisons.
5. Select **Generate AI Recommendation**.
6. Review the generated report and work-order information.

The backend currently reads the maintenance PDF bundled in `backend/data/`; selecting a different PDF in the frontend does not change the PDF used by the API.

---

## Docker

The repository contains separate Dockerfiles for the backend and frontend.

### Build the backend image

From the repository root:

```bash
docker build -t aerokare-backend:local ./backend
```

Run it:

```bash
docker run --rm -p 8000:8000 \
  -e AI_CREDITS_API_KEY="your-api-key" \
  -e AI_CREDITS_BASE_URL="your-openai-compatible-base-url" \
  -e AI_CREDITS_MODEL="gpt-4o-mini" \
  aerokare-backend:local
```

### Build the frontend image

```bash
docker build \
  --build-arg VITE_API_BASE_URL=/api \
  -t aerokare-frontend:local \
  ./frontend
```

The frontend image uses a multi-stage build: Node builds the Vite application and Nginx serves the resulting static files. Its Nginx configuration proxies `/api/` to the Kubernetes backend service name. For a standalone Docker run, that upstream must resolve on the same Docker network; the checked-in Nginx upstream is designed for the Kubernetes service.

---

## Deploy to AWS EKS with Terraform

The Terraform configuration is in `terraform/`.

### Infrastructure provisioned

The checked-in Terraform configuration defines:

- AWS VPC with public and private subnets across two Availability Zones
- Single NAT gateway
- Amazon ECR repository
- GitHub Actions OIDC identity provider
- IAM role for GitHub Actions with ECR permissions and EKS access
- Amazon EKS cluster with public API endpoint access enabled
- EKS managed node group using `m7i-flex.large`

### Prerequisites

- An AWS account and credentials configured locally
- AWS CLI
- Terraform
- `kubectl`
- A GitHub repository where the project is hosted

### 1. Configure Terraform variables

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars
```

Edit `terraform.tfvars`:

```hcl
github_org  = "YOUR_GITHUB_OWNER"
github_repo = "YOUR_GITHUB_REPOSITORY"
# aws_region defaults to ap-south-1
```

### 2. Initialize and validate

```bash
terraform init
terraform fmt -recursive
terraform validate
terraform plan
```

Review the complete plan before applying. The infrastructure includes chargeable AWS resources, including EKS worker nodes, NAT gateway, load balancer, and related networking resources.

### 3. Create the infrastructure

```bash
terraform apply
```

After successful provisioning, retrieve the outputs:

```bash
terraform output
terraform output -raw github_role_arn
terraform output -raw ecr_repository_url
terraform output -raw cluster_name
```

The configured cluster name is `aircraft-management-eks`.

### 4. Configure GitHub repository secrets

In the GitHub repository, open **Settings → Secrets and variables → Actions** and add:

| Secret | Value |
|---|---|
| `AWS_ROLE_ARN` | Terraform output `github_role_arn` |
| `AI_CREDITS_API_KEY` | AI Credits API key |
| `AI_CREDITS_BASE_URL` | OpenAI-compatible AI Credits base URL |

The workflow uses GitHub OIDC to assume the AWS role. It does not require long-lived AWS access keys in GitHub secrets.

### 5. Deploy the application

Push to the `main` branch or run the workflow manually from the Actions tab.

The workflow builds both Docker images, pushes them to the same ECR repository with separate backend and frontend tags, updates the EKS kubeconfig, creates the Kubernetes namespace and AI secrets, and applies the deployments and services.

### 6. Get the public application endpoint

```bash
aws eks update-kubeconfig \
  --region ap-south-1 \
  --name aircraft-management-eks

kubectl get pods -n aircraft-management
kubectl get services -n aircraft-management
```

Wait for the `EXTERNAL-IP` field of `aircraft-management-frontend` to show the AWS load balancer hostname. Open that hostname in a browser.

For additional deployment notes, see [`AWS_DEPLOYMENT.md`](AWS_DEPLOYMENT.md).

---

## GitHub Actions CI/CD

Workflow file: `.github/workflows/deploy.yml`

The workflow is triggered by:
- Pushes to `main`
- Manual `workflow_dispatch` runs

### Pipeline stages

1. Check out the repository.
2. Generate and inspect GitHub OIDC token claims (the token itself is not printed).
3. Assume the AWS IAM role using GitHub OIDC.
4. Verify the AWS identity.
5. Authenticate Docker to Amazon ECR.
6. Build and push the backend image.
7. Build and push the frontend image.
8. Configure `kubectl` for the EKS cluster.
9. Apply the namespace and create/update the Kubernetes secret from GitHub Actions secrets.
10. Deploy the backend and wait for its rollout.
11. Deploy the frontend and wait for its rollout.
12. Display deployment, pod, and service status.

Images use the Git commit SHA in their tags, for example `backend-<commit-sha>` and `frontend-<commit-sha>`.

---

## Kubernetes Deployment

Kubernetes manifests are stored in `k8s/`.

| Manifest | Purpose |
|---|---|
| `namespace.yaml` | Creates the `aircraft-management` namespace |
| `backend-deployment.yaml` | Runs the FastAPI backend |
| `backend-service.yaml` | Exposes the backend internally using `ClusterIP` |
| `frontend-deployment.yaml` | Runs the React static site served by Nginx |
| `frontend-service.yaml` | Exposes the frontend using a public `LoadBalancer` Service |

The frontend Nginx configuration forwards `/api/` requests to `aircraft-management-backend:8000` inside the cluster. The backend Deployment reads AI credentials from the Kubernetes Secret `aircraft-management-secrets`.

Useful commands:

```bash
kubectl get deployments,pods,services -n aircraft-management
kubectl rollout status deployment/aircraft-management-backend -n aircraft-management
kubectl rollout status deployment/aircraft-management-frontend -n aircraft-management
kubectl logs deployment/aircraft-management-backend -n aircraft-management
kubectl describe pods -n aircraft-management
```

---

## Configuration Reference

| Variable | Required | Description |
|---|---:|---|
| `AI_CREDITS_API_KEY` | Yes for AI analysis | API key for the AI Credits service |
| `AI_CREDITS_BASE_URL` | Yes for AI analysis | OpenAI-compatible API base URL |
| `AI_CREDITS_MODEL` | No | Model name; defaults to `gpt-4o-mini` |
| `VITE_API_BASE_URL` | No | Frontend API base path; defaults to `/api` |
| `aws_region` | No | Terraform AWS region; defaults to `ap-south-1` |
| `github_org` | Yes for Terraform | GitHub user or organization name |
| `github_repo` | Yes for Terraform | GitHub repository name |

Do not commit real API keys, AWS credentials, Terraform state, or sensitive plan files.

---

## Security and Operational Notes

- Use IAM roles and short-lived OIDC credentials for CI/CD rather than storing long-lived AWS access keys.
- Keep AI provider credentials in GitHub Actions secrets and Kubernetes Secrets; never hard-code them in source code.
- The backend CORS configuration currently allows all origins. Restrict it to trusted frontend origins before production use.
- The EKS API endpoint is configured for public access. Review and restrict cluster access according to your environment's security requirements.
- The GitHub Actions role receives EKS cluster-admin access through an EKS access entry in the current Terraform configuration. This is convenient for the demonstration workflow but broader than a least-privilege production deployment role.
- The frontend is internet-facing through a Kubernetes `LoadBalancer` Service. Add TLS, domain configuration, and appropriate ingress/network controls before production use.
- The current Terraform configuration uses a single NAT gateway and managed worker nodes. Review availability, scaling, and cost requirements before production use.
- The repository archive contains Terraform-generated artifacts (`terraform-state-backup.json` and `tfplan`). Review these before publishing the repository. Do not commit Terraform state or saved plan files to a public repository; remove them from version control and use a secured remote state backend with locking for ongoing infrastructure work.
- The sample dataset and maintenance manual are project assets. Confirm you have the rights to redistribute them before publishing.

## Limitations and Future Improvements

The following are useful next steps; they are not claimed as completed features:

- Add tests for analytics calculations, API validation, and AI response parsing.
- Allow the user-selected maintenance PDF to be uploaded and processed by the backend instead of always using the bundled manual.
- Add stronger request schemas and validation for the AI report response.
- Add authentication, authorization, rate limiting, and stricter CORS settings.
- Introduce a secure remote Terraform state backend and remove generated state/plan artifacts from source control.
- Use least-privilege IAM permissions for the CI/CD role and restrict EKS API access.
- Add TLS and a managed ingress or gateway for the public frontend.
- Add observability, metrics, tracing, structured logs, and alerting.
- Add a persistent data store and history of uploaded assessments and generated work orders.
- Add human approval and audit trails for maintenance recommendations.

---

## Disclaimer

AeroKare Maintenance is an educational and demonstration application. It is not certified for aircraft maintenance, airworthiness assessment, or flight-release decisions. All outputs must be reviewed by qualified personnel and checked against approved, current maintenance documentation and applicable aviation regulations.
