- [x] Scan with AI to find all PII and sensitive details (other than git identity)
- [x] Scan git history to scrub those references and force push clean state
- [ ] Refactor personal configs and preferences into a separate folder, referencing from modules
- [ ] Implement BitWarden CLI `bws` as a module with simple interface/schema to let it be replaced
  (via existing secret function as a --provider option)
- [ ] Load personal secrets and configs from bitwarden, remove from git
- [ ] Need a docs update to reference all the secret values I export, to help set them up as needed
