# logs

Audit trail of `make publish`. Each run writes `publish-YYYYMMDD-HHMMSS.log` with the source experiment, the checkpoint filename, and the paths copied into `deploy/app/`. `latest.log` stores the path of the newest log, relative to the product repo root.

Log files are gitignored. From `deploy/`:

```bash
make deployment-logs
```
