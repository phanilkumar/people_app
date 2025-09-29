### Rack::Attack Dynamic Blocklist (Solid Cache)

This app uses Rack::Attack to protect against abuse (rate limiting, blocklists). In production, `Rails.cache` is Solid Cache, so blocks persist durably and can expire automatically.

#### Commands (rake tasks)

- Block an IP (default 24h):
  - `bin/rails "rack_attack:block_ip[1.2.3.4,86400]"`
  - Omitting TTL uses 86,400 seconds (24 hours).

- Unblock an IP:
  - `bin/rails "rack_attack:unblock_ip[1.2.3.4]"`

- List currently blocked IP keys (MemoryStore only):
  - `bin/rails rack_attack:list_blocked`
  - Note: Solid Cache does not expose key iteration; use your DB to inspect `solid_cache_entries` if needed.

#### How it works

- Rack::Attack checks a cache key per request:
  - Key: `blocked:<IP>`
  - When present and truthy, the request is blocklisted and returns HTTP 403.
- Keys are stored in `Rails.cache`:
  - Production: `:solid_cache_store` (DB-backed, durable, expirable)
  - Development/Test: in-memory unless configured otherwise

#### Code locations
- Initializer: `config/initializers/rack_attack.rb`
  - Dynamic blocklist:
  - `blocklist('dynamic blocklist') { |req| Rails.cache.read("blocked:#{req.ip}") }`
- Rake tasks: `lib/tasks/rack_attack.rake`

#### Observability (logging)
- Built-in subscriber: defined inside `config/initializers/rack_attack.rb`.
  - Logs `blocklist` and `throttle` events with IP, path, UA.
  - Example:
    - `Rack::Attack: throttle - logins/ip - IP: 1.2.3.4, Path: /users/sign_in, UA: ...`
- Optional external subscriber: `config/initializers/rack_attack_notifications.rb`
  - Enable with `RACK_ATTACK_EXTERNAL_NOTIFICATIONS=1`.
  - Same event payload; extend here to forward to Slack/alerting.

#### Throttles and limits
- `req/ip`: Overall request rate per IP (`RACK_ATTACK_REQ_IP_LIMIT` per `RACK_ATTACK_REQ_IP_PERIOD`).
- `logins/ip`: Login attempts per IP (`RACK_ATTACK_LOGIN_LIMIT` per `RACK_ATTACK_LOGIN_PERIOD`).
- `logins/ip+account`: Login attempts per IP+account identifier (account = first present key from `RACK_ATTACK_LOGIN_PARAM_KEYS`).
- `logins/account`: Login attempts per account across all IPs.
- `password_resets/ip`: Password reset attempts per IP (`RACK_ATTACK_PWRESET_*`).

#### Adaptive throttling (failed logins)
- Warden hooks: `config/initializers/warden_hooks.rb`
  - On failure, sets `failed_login:<ip>[:<account>]` in `Rails.cache` for `RACK_ATTACK_FAILED_LOGIN_TTL` seconds.
  - On success, clears the failure flag for that IP.
- Throttle: `failed-logins/ip` applies only when the failure flag exists (`RACK_ATTACK_FAILED_LOGIN_LIMIT` per `RACK_ATTACK_FAILED_LOGIN_PERIOD`).
- Account discriminator keys: from `RACK_ATTACK_LOGIN_PARAM_KEYS` (e.g., `email,firstname,lastname,login,phone`). When `RACK_ATTACK_FAILED_LOGINS_VARY_BY_ACCOUNT=1`, adaptive throttling keys by IP+account; otherwise IP only.

#### Geo/IP country block
- Service: `app/services/geo_ip_service.rb` (providers: ipapi.co default, ipinfo.io optional, MaxMind local DB)
- Env vars:
  - `RACK_ATTACK_BLOCK_COUNTRIES`: comma-separated ISO 3166-1 alpha-2 codes, e.g. `RU,IR`
  - `GEOIP_PROVIDER`: `ipapi` (default) | `ipinfo` | `maxmind`
  - `GEOIP_CACHE_TTL`: cache seconds (default 21600)
  - `IPAPI_API_KEY` or `IPINFO_TOKEN`: optional provider credentials
  - `MAXMIND_DB_PATH`: absolute path to `GeoLite2-Country.mmdb` or `GeoLite2-City.mmdb`
- Behavior: if a request IP resolves to a blocked country, the request is blocklisted with HTTP 403.
- Notes: internal/private IPs are skipped; network timeouts are short and fail-open (no block).

Example (MaxMind):
```bash
export GEOIP_PROVIDER=maxmind
export MAXMIND_DB_PATH=/app/data/GeoLite2-Country.mmdb
export RACK_ATTACK_BLOCK_COUNTRIES=RU,IR
```

#### Tips
- Use shorter TTLs to reduce manual cleanups (e.g., 2 hours = 7200 seconds).
- For incident response, consider scripting blocks with Kamal:
  - `kamal app exec bin/rails "rack_attack:block_ip[1.2.3.4,7200]"`
- For observability, use the notifications subscriber above to capture blocks and throttles.

#### ENV quick reference (see `env.example`)
```bash
RACK_ATTACK_REQ_IP_LIMIT=300
RACK_ATTACK_REQ_IP_PERIOD=300
RACK_ATTACK_LOGIN_LIMIT=10
RACK_ATTACK_LOGIN_PERIOD=60
RACK_ATTACK_FAILED_LOGIN_LIMIT=5
RACK_ATTACK_FAILED_LOGIN_PERIOD=20
RACK_ATTACK_FAILED_LOGIN_TTL=300
RACK_ATTACK_FAILED_LOGINS_VARY_BY_ACCOUNT=1
RACK_ATTACK_LOGIN_PARAM_KEYS="email,firstname,lastname,login,phone"
RACK_ATTACK_PWRESET_LIMIT=5
RACK_ATTACK_PWRESET_PERIOD=3600
# Optional
RACK_ATTACK_BLOCKED_IPS=""
RACK_ATTACK_BLOCK_COUNTRIES=""
RACK_ATTACK_EXTERNAL_NOTIFICATIONS=0
```
