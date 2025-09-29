# Rack Attack Environment Variables

This document describes all environment variables used to configure Rack Attack security controls.

## Global Request Throttling

Controls the overall request rate per IP address.

| Variable | Default | Description |
|----------|---------|-------------|
| `RACK_ATTACK_REQ_IP_LIMIT` | `300` | Maximum requests per IP per period |
| `RACK_ATTACK_REQ_IP_PERIOD` | `300` | Time period in seconds (5 minutes) |

## Login Attempt Throttling

Controls login attempt rates to prevent brute force attacks.

### Per IP Throttling
| Variable | Default | Description |
|----------|---------|-------------|
| `RACK_ATTACK_LOGIN_IP_LIMIT` | `20` | Maximum login attempts per IP per period |
| `RACK_ATTACK_LOGIN_IP_PERIOD` | `60` | Time period in seconds (1 minute) |

### Per IP+Account Throttling
| Variable | Default | Description |
|----------|---------|-------------|
| `RACK_ATTACK_LOGIN_ACCOUNT_LIMIT` | `10` | Maximum login attempts per IP+account per period |
| `RACK_ATTACK_LOGIN_ACCOUNT_PERIOD` | `60` | Time period in seconds (1 minute) |

## Adaptive Failed Login Throttling

Provides short-burst throttling for IPs/accounts with recent failed login attempts.

| Variable | Default | Description |
|----------|---------|-------------|
| `RACK_ATTACK_FAILED_LOGIN_LIMIT` | `5` | Maximum attempts per IP+account with failed login history |
| `RACK_ATTACK_FAILED_LOGIN_PERIOD` | `20` | Time period in seconds for failed login throttling |
| `RACK_ATTACK_FAILED_LOGIN_TTL` | `60` | TTL in seconds for failed login counters in cache |

## Password Reset Throttling

Controls password reset request rates.

| Variable | Default | Description |
|----------|---------|-------------|
| `RACK_ATTACK_PWRESET_LIMIT` | `5` | Maximum password reset requests per IP per period |
| `RACK_ATTACK_PWRESET_PERIOD` | `3600` | Time period in seconds (1 hour) |

## Logging Control

Controls Rack Attack logging behavior.

| Variable | Default | Description |
|----------|---------|-------------|
| `RACK_ATTACK_ENABLE_LOGGING` | `1` | Enable/disable Rack Attack logging (1=enabled, 0=disabled) |

## Optional Security Features

### Static IP Blocklist
| Variable | Default | Description |
|----------|---------|-------------|
| `RACK_ATTACK_BLOCKED_IPS` | (none) | Comma-separated list of IPs to block |

### Geographic Blocking
| Variable | Default | Description |
|----------|---------|-------------|
| `RACK_ATTACK_BLOCK_COUNTRIES` | (none) | Comma-separated list of country codes to block |
| `GEOIP_PROVIDER` | (none) | GeoIP service provider (ipapi, ipinfo, maxmind) |
| `GEOIP_CACHE_TTL` | `21600` | GeoIP cache TTL in seconds |

### GeoIP Service Configuration
| Variable | Default | Description |
|----------|---------|-------------|
| `IPAPI_API_KEY` | (none) | API key for ipapi.co service |
| `IPINFO_TOKEN` | (none) | Token for ipinfo.io service |
| `MAXMIND_DB_PATH` | (none) | Path to MaxMind GeoLite2 database file |

## Example Configuration

### Development Environment
```bash
# Relaxed limits for development
RACK_ATTACK_REQ_IP_LIMIT=1000
RACK_ATTACK_REQ_IP_PERIOD=300
RACK_ATTACK_LOGIN_IP_LIMIT=50
RACK_ATTACK_LOGIN_IP_PERIOD=60
RACK_ATTACK_FAILED_LOGIN_LIMIT=10
RACK_ATTACK_FAILED_LOGIN_PERIOD=30
RACK_ATTACK_ENABLE_LOGGING=1
```

### Production Environment
```bash
# Strict limits for production
RACK_ATTACK_REQ_IP_LIMIT=300
RACK_ATTACK_REQ_IP_PERIOD=300
RACK_ATTACK_LOGIN_IP_LIMIT=20
RACK_ATTACK_LOGIN_IP_PERIOD=60
RACK_ATTACK_LOGIN_ACCOUNT_LIMIT=5
RACK_ATTACK_LOGIN_ACCOUNT_PERIOD=60
RACK_ATTACK_FAILED_LOGIN_LIMIT=3
RACK_ATTACK_FAILED_LOGIN_PERIOD=15
RACK_ATTACK_PWRESET_LIMIT=3
RACK_ATTACK_PWRESET_PERIOD=3600
RACK_ATTACK_ENABLE_LOGGING=1
```

### High-Security Environment
```bash
# Very strict limits for high-security applications
RACK_ATTACK_REQ_IP_LIMIT=100
RACK_ATTACK_REQ_IP_PERIOD=300
RACK_ATTACK_LOGIN_IP_LIMIT=5
RACK_ATTACK_LOGIN_IP_PERIOD=60
RACK_ATTACK_LOGIN_ACCOUNT_LIMIT=3
RACK_ATTACK_LOGIN_ACCOUNT_PERIOD=60
RACK_ATTACK_FAILED_LOGIN_LIMIT=2
RACK_ATTACK_FAILED_LOGIN_PERIOD=10
RACK_ATTACK_PWRESET_LIMIT=2
RACK_ATTACK_PWRESET_PERIOD=3600
RACK_ATTACK_BLOCKED_IPS=1.2.3.4,5.6.7.8
RACK_ATTACK_BLOCK_COUNTRIES=RU,IR,CN
RACK_ATTACK_ENABLE_LOGGING=1
```

## How It Works

1. **Global Throttling**: Limits total requests per IP to prevent DDoS
2. **Login Throttling**: Limits login attempts per IP and per account
3. **Adaptive Throttling**: Tracks failed login attempts and applies stricter limits
4. **Password Reset Throttling**: Prevents abuse of password reset functionality
5. **Geographic Blocking**: Optionally blocks requests from specific countries
6. **Static Blocking**: Optionally blocks specific IP addresses

## Monitoring

Enable logging to monitor Rack Attack activity:

```bash
# View Rack Attack logs
docker compose logs web | grep "Rack Attack"

# Monitor throttled requests
docker compose logs web | grep "throttled"

# Monitor blocked requests
docker compose logs web | grep "blocked"
```

## Troubleshooting

### Common Issues

1. **Too Restrictive**: Increase limits for legitimate users
2. **Not Restrictive Enough**: Decrease limits for better security
3. **Cache Issues**: Check cache store configuration
4. **Logging Issues**: Verify `RACK_ATTACK_ENABLE_LOGGING=1`

### Testing Configuration

```bash
# Test current configuration
docker compose exec web rails runner "
  puts 'Current Rack Attack Configuration:'
  puts 'REQ_IP_LIMIT: #{ENV[\"RACK_ATTACK_REQ_IP_LIMIT\"] || 300}'
  puts 'LOGIN_IP_LIMIT: #{ENV[\"RACK_ATTACK_LOGIN_IP_LIMIT\"] || 20}'
  puts 'FAILED_LOGIN_LIMIT: #{ENV[\"RACK_ATTACK_FAILED_LOGIN_LIMIT\"] || 5}'
  puts 'ENABLE_LOGGING: #{ENV[\"RACK_ATTACK_ENABLE_LOGGING\"] || \"1\"}'
"
```

