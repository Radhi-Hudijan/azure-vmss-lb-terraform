# Azure VMSS + Load Balancer + Autoscaling (Terraform)

A production-style Azure infrastructure built entirely with Terraform. It deploys a
**Linux Virtual Machine Scale Set (VMSS)** running Apache/PHP behind a **Standard
Load Balancer**, with **autoscaling**, secure networking, and **outbound-only internet
via a NAT Gateway**. Instances have **no public IPs** — the only inbound path is the
load balancer, and the only outbound path is the NAT Gateway.

---

## 🏗️ Architecture

```
                        Internet
                           │  (inbound: HTTP :80)
                           ▼
                 ┌───────────────────────┐
                 │  Standard Load Balancer│  ◄── Public IP + DNS name (FQDN)
                 │  frontend :80          │
                 │  health probe (HTTP)   │
                 └──────────┬────────────┘
                            ▼  backend pool (NIC-based)
                 ┌───────────────────────┐
                 │  VMSS (Flexible mode)  │  private IPs only
                 │  Apache + PHP          │  autoscaled on CPU
                 │  Ubuntu 22.04 (Gen2)   │
                 └──────────┬────────────┘
                            ▼  (outbound only)
                 ┌───────────────────────┐
                 │      NAT Gateway       │  ◄── Public IP (egress)
                 └──────────┬────────────┘
                            ▼
                        Internet
```

**Security model:** instances are never directly reachable from the internet.
Inbound traffic is forced through the load balancer; outbound traffic (package
installs, etc.) flows through the NAT Gateway. An NSG on the subnet allows only the
health probe + HTTP.

---

## 📁 Project structure

| File | Purpose |
|------|---------|
| `provider.tf` | Azure provider config (`azurerm ~> 4.8`, requires `subscription_id`) |
| `backend.tf` | Remote state backend configuration |
| `create-backend.sh` | Helper script to bootstrap the remote state backend |
| `variables.tf` | Input variables (environment, region, etc.) |
| `network.tf` | VNet, subnet, NSG, public IP, Load Balancer, backend pool, health probe, LB rule, NAT Gateway |
| `vmss.tf` | Linux VM Scale Set (Gen2 image, `custom_data`, NIC → backend pool wiring) |
| `autoscaling.tf` | Autoscale settings (min/max/default + CPU-based scale rules) |
| `outputs.tf` | Useful outputs (LB public IP, FQDN/URL) |
| `user_data.sh` | Cloud-init startup script — installs Apache/PHP and serves the app |

---

## ✅ Prerequisites

- [Terraform](https://developer.hashicorp.com/terraform/downloads) >= 1.9.0
- [Azure CLI](https://learn.microsoft.com/cli/azure/install-azure-cli) (logged in via `az login`)
- An Azure subscription

Set your subscription (required by azurerm v4.x):

```bash
export ARM_SUBSCRIPTION_ID="<your-subscription-id>"
az account set --subscription "$ARM_SUBSCRIPTION_ID"
```

---

## 🚀 Deployment

```bash
# (optional) bootstrap remote state backend
./create-backend.sh

# initialize providers + backend
terraform init

# review the plan
terraform plan

# deploy
terraform apply
```

After apply, grab the endpoint from the outputs:

```bash
terraform output load_balancer_public_ip
# e.g. 48.216.137.236
```

Then open it in a browser or test with curl:

```bash
curl -v http://<load_balancer_public_ip>
# or use the DNS name:
curl -v http://project-lb-<env>-<random>.eastus.cloudapp.azure.com
```

---

## 🔍 Verifying it works

**See the app:**
```bash
curl http://<lb-ip>
```

**Watch the load balancer rotate across instances** (each response reports its hostname):
```bash
for i in {1..6}; do curl -s http://<lb-ip> | grep -i hello; done
# alternates between project-vmss_0 and project-vmss_1
```

**Debug metadata endpoint** (served separately so it doesn't override the app):
```bash
curl http://<lb-ip>/metadata.html
```

---

## 🧠 Key design decisions & lessons learned

- **`custom_data`, not `user_data`** — Azure auto-executes `custom_data` via cloud-init
  on first boot; `user_data` is only metadata retrievable via IMDS and is **not** run.
- **NIC-based backend pool tied to the VMSS** — via
  `load_balancer_backend_address_pool_ids` in the VMSS `ip_configuration`, so new
  instances auto-register/de-register as the set scales.
- **Gen2 image required for modern VM sizes** — the image SKU must be `*-gen2`
  (e.g. `22_04-lts-gen2`) to boot newer size families.
- **NSG source semantics** — a public LB preserves the **client's real source IP**, so
  you cannot restrict inbound to "only the LB." You need an `AzureLoadBalancer` rule
  (health probe) **and** an `Internet`/CIDR rule (user traffic).
- **NAT Gateway for egress** — required for Flexible-orchestration VMSS to reach the
  internet (e.g. `apt-get install`) since it has no default outbound access. NAT
  Gateway always takes precedence over LB outbound rules.
- **Apache `DirectoryIndex` order** — `index.php` must outrank `index.html`, otherwise
  the wrong file is served.

---

## 🧹 Cleanup

To avoid ongoing charges (Standard LB, public IPs, NAT Gateway, and VM instances all
incur cost):

```bash
terraform destroy
```

---

## 🔐 Notes

- No secrets or subscription IDs are committed — `subscription_id` is supplied via
  the `ARM_SUBSCRIPTION_ID` environment variable.
- For production, lock the NSG HTTP rule to a specific CIDR instead of `Internet`, and
  use **Azure Bastion** for admin SSH rather than exposing port 22.

---

*Built with Terraform on Azure · Ubuntu 22.04 (Gen2) · Standard Load Balancer · NAT Gateway · Autoscale.*
