# ── HTTPS 스위치 (도메인 준비되면 true) ──
variable "enable_https" {
  type    = bool
  default = false
}

variable "domain" {
  type        = string
  default     = ""
  description = "가비아 도메인 (enable_https = true 일 때 필요)"
}

# ── ansible-pull ──
variable "repo_url" {
  type    = string
  default = "https://github.com/WhiteSna/Cloudinfra_CatTeam.git"
}

variable "repo_branch" {
  type    = string
  default = "main"
}

# ── .env 의 DATABASE_URL ──
variable "db_host" {
  type    = string
  default = "10.0.100.160"
}

variable "db_name" {
  type = string
}

variable "db_user" {
  type = string
}

variable "db_password" {
  type      = string
  sensitive = true
}