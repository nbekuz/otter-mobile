# Local env restore (after clone)

```bash
tar -xzf secrets/local-env-backup.tar.gz
```

This unpacks `.env`, `.env.bak`, and the Google Desktop `client_secret_*.json`
into the repo root. Android signing keystore is already under `android/`.
