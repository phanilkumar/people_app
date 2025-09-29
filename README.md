### Project Documentation

All documentation has moved to the `docs/` directory.

- See `docs/README.md` for the main project overview
- Security ops: `docs/rack_attack_blocklist.md`

#### ENV quickstart (Rack::Attack & GeoIP)
Add these to `.env` (override per environment):

```bash
# Rack::Attack baseline
RACK_ATTACK_REQ_IP_LIMIT=300
RACK_ATTACK_REQ_IP_PERIOD=300
RACK_ATTACK_LOGIN_LIMIT=10
RACK_ATTACK_LOGIN_PERIOD=60
RACK_ATTACK_FAILED_LOGIN_LIMIT=5
RACK_ATTACK_FAILED_LOGIN_PERIOD=20
RACK_ATTACK_FAILED_LOGIN_TTL=300
RACK_ATTACK_FAILED_LOGINS_VARY_BY_ACCOUNT=1
RACK_ATTACK_LOGIN_PARAM_KEYS="email,firstname,lastname,login,phone"

# Optional Geo/IP
# RACK_ATTACK_BLOCK_COUNTRIES="RU,IR"
# GEOIP_PROVIDER=ipapi  # or ipinfo or maxmind
# MAXMIND_DB_PATH=/app/data/GeoLite2-Country.mmdb
```
- Setup guides:
  - `docs/DATABASE_SETUP_GUIDE.md`
  - `docs/OAUTH_SETUP_GUIDE.md`
  - `docs/OAUTH_CREDENTIALS_SECURITY.md`
  - `docs/PRODUCTION_EMAIL_SETUP.md`
  - `docs/README-Docker.md`
