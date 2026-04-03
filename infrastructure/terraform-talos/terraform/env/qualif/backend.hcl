# ── Backend HTTP GitLab — workspace : qualif ─────────────────────────────────
# Le token d'accès est injecté via la variable CI/CD : TF_HTTP_PASSWORD

address        = "https://gitlab.com/api/v4/projects/<GITLAB_PROJECT_ID>/terraform/state/qualif"
lock_address   = "https://gitlab.com/api/v4/projects/<GITLAB_PROJECT_ID>/terraform/state/qualif/lock"
unlock_address = "https://gitlab.com/api/v4/projects/<GITLAB_PROJECT_ID>/terraform/state/qualif/lock"
username       = "gitlab-ci-token"
lock_method    = "POST"
unlock_method  = "DELETE"
retry_wait_min = 5
