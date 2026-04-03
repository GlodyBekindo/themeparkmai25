# ── Backend HTTP GitLab — workspace : home ────────────────────────────────────
# Le token d'accès est injecté via la variable CI/CD : TF_HTTP_PASSWORD
# Pour un usage local, exporter : export TF_HTTP_PASSWORD=<gitlab_token>

address        = "https://gitlab.com/api/v4/projects/<GITLAB_PROJECT_ID>/terraform/state/home"
lock_address   = "https://gitlab.com/api/v4/projects/<GITLAB_PROJECT_ID>/terraform/state/home/lock"
unlock_address = "https://gitlab.com/api/v4/projects/<GITLAB_PROJECT_ID>/terraform/state/home/lock"
username       = "gitlab-ci-token"
lock_method    = "POST"
unlock_method  = "DELETE"
retry_wait_min = 5
