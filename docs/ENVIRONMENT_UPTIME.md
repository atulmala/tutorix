# Tutorix environment uptime (EC2)

Google Play / App Store release means **production must stay up 24×7**. During **closed testing + QA on staging**, keep **staging running** as well until that window ends.

## Instances (us-east-1)

| Environment | Name tag | Instance ID | Public IP | Hostnames |
|-------------|----------|-------------|-----------|-----------|
| **Production** | `tutorix-production` | `i-02c8f353467b88ec9` | `100.24.243.181` | `www.tutorix.tech`, `admin.tutorix.tech` |
| **Staging** | `tutorix-dev` | `i-066ca9810c7218e87` | `54.243.76.164` | `dev.tutorix.tech`, `dev-admin.tutorix.tech` |

Both use the same Docker stack — see [DEPLOYMENT_EC2.md](./DEPLOYMENT_EC2.md).

## Policy

| Environment | Target uptime |
|-------------|----------------|
| **Production** | **24×7** (no nightly stop) |
| **Staging** | **24×7** while Play closed testing / vendor QA is in progress; stop manually when done |

### Legacy schedule (09:00–22:00 IST) — turn off in AWS

If instances are **stopped outside that window** or **only run daytime**, the old **EventBridge / Instance Scheduler** rules are probably still active (start **03:30 UTC**, stop **16:30 UTC** ≈ 09:00–22:00 IST).

Repo policy is **24×7 for both** until you revert staging; **disabling those rules requires an AWS principal that can edit EventBridge/Scheduler** (the `classup` IAM user cannot `ListRules`). After you disable stop/start schedules, instances stay up until someone stops them or a rule is re-enabled.

**Dec 2025:** Both EventBridge/Scheduler rules that enforced 09:00–22:00 IST were **disabled** in the AWS console — instances should stay running until manually stopped or rules are re-enabled.

If either host is **stopped** unexpectedly, check EC2 state and run `bash scripts/tutorix-aws-env.sh <production|staging> start`.

## One-time AWS change (admin console)

The IAM user `classup` can start/stop EC2 and use SSM but **cannot** list or edit EventBridge rules. Someone with **EventBridge / Scheduler** access must:

1. Open **EventBridge** → **Rules** (or **Scheduler** → **Schedules**) in **us-east-1**.
2. Find rules that **start** and **stop** Tutorix EC2 instances (names often include `tutorix`, `start`, `stop`, or **Instance Scheduler** stack outputs).
3. **Production (`i-02c8f353467b88ec9`) and staging (`i-066ca9810c7218e87`):**
   - **Disable or remove** the **stop** rule (16:30 UTC / 22:00 IST) for **both** instances while you need 24×7.
   - **Disable** the **start** rule (03:30 UTC / 09:00 IST) if you no longer want daytime-only windows — or leave start disabled and keep instances running manually.
   - Alternatively assign **always-on** in [Instance Scheduler](https://docs.aws.amazon.com/solutions/latest/instance-scheduler-on-aws/welcome.html) and remove both from “office hours” periods.

If you use **Instance Scheduler** (DynamoDB registry rather than tags), open the solution’s **Schedules** / **Periods** in the stack console and register **only staging** for manual or ad-hoc use — **exclude production** from stop periods.

After changes, confirm both instances stay **running** past **22:00 IST** without a scheduled stop.

## Manual start / stop (CLI)

From the repo root (AWS credentials with `ec2:StartInstances` / `StopInstances` and SSM):

```bash
# Production — should rarely be needed after scheduler fix
bash scripts/tutorix-aws-env.sh production start
bash scripts/tutorix-aws-env.sh production status

# Staging — for testing only
bash scripts/tutorix-aws-env.sh staging start
# … run tests …
bash scripts/tutorix-aws-env.sh staging stop
```

`start` waits for the instance, then runs `docker compose up -d` via **SSM** as `ssm-user` in `/home/ssm-user/tutorix`.

`stop` only stops the **EC2** instance (apps go down with the host). Staging RDS, if shared, is unchanged — only start staging when the database is reachable.

## After production starts (cold boot)

1. Instance reaches **running**.
2. SSM agent online (typically &lt; 2 minutes).
3. Compose brings up `api`, `web`, `admin` (see script).
4. Smoke test:

```bash
curl -sI https://www.tutorix.tech/ | head -1
curl -s -o /dev/null -w "%{http_code}\n" -X POST https://www.tutorix.tech/api/graphql \
  -H 'Content-Type: application/json' -d '{"query":"{ __typename }"}'
```

## Related

- [DEPLOYMENT_EC2.md](./DEPLOYMENT_EC2.md) — deploy and env vars
- [STORE_LISTING.md](./STORE_LISTING.md) — store release (production must be always available)