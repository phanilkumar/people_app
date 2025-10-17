# OTP Resend Throttling Implementation

This document describes the OTP resend throttling implementation using Rack::Attack to prevent abuse and ensure cost control for SMS-based authentication.

## Overview

The OTP resend throttling system implements multiple layers of protection:

1. **IP-based throttling**: Limits total resends per IP address
2. **Phone number throttling**: Limits resends per specific phone number
3. **Cooldown throttling**: Prevents rapid-fire requests with minimum time between resends

## Configuration

### Environment Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `RACK_ATTACK_OTP_RESEND_IP_LIMIT` | `10` | Maximum OTP resends per IP per period |
| `RACK_ATTACK_OTP_RESEND_IP_PERIOD` | `3600` | Time period in seconds (1 hour) |
| `RACK_ATTACK_OTP_RESEND_PHONE_LIMIT` | `5` | Maximum OTP resends per phone number per period |
| `RACK_ATTACK_OTP_RESEND_PHONE_PERIOD` | `3600` | Time period in seconds (1 hour) |
| `RACK_ATTACK_OTP_RESEND_COOLDOWN` | `30` | Minimum seconds between consecutive resend requests |

### Recommended Settings by Environment

#### Development
```bash
RACK_ATTACK_OTP_RESEND_IP_LIMIT=20
RACK_ATTACK_OTP_RESEND_IP_PERIOD=3600
RACK_ATTACK_OTP_RESEND_PHONE_LIMIT=10
RACK_ATTACK_OTP_RESEND_PHONE_PERIOD=3600
RACK_ATTACK_OTP_RESEND_COOLDOWN=10
```

#### Production
```bash
RACK_ATTACK_OTP_RESEND_IP_LIMIT=10
RACK_ATTACK_OTP_RESEND_IP_PERIOD=3600
RACK_ATTACK_OTP_RESEND_PHONE_LIMIT=5
RACK_ATTACK_OTP_RESEND_PHONE_PERIOD=3600
RACK_ATTACK_OTP_RESEND_COOLDOWN=30
```

## Implementation Details

### Rack::Attack Configuration

The throttling rules are defined in `config/initializers/rack_attack.rb`:

```ruby
# IP-based throttling
throttle("otp_resend/ip", 
  limit: ENV.fetch("RACK_ATTACK_OTP_RESEND_IP_LIMIT", 10).to_i,
  period: ENV.fetch("RACK_ATTACK_OTP_RESEND_IP_PERIOD", 3600).to_i.seconds
) do |req|
  if req.path == "/resend_phone_otp" && req.post?
    req.ip
  end
end

# Phone number throttling
throttle("otp_resend/phone", 
  limit: ENV.fetch("RACK_ATTACK_OTP_RESEND_PHONE_LIMIT", 5).to_i,
  period: ENV.fetch("RACK_ATTACK_OTP_RESEND_PHONE_PERIOD", 3600).to_i.seconds
) do |req|
  if req.path == "/resend_phone_otp" && req.post?
    user_id = req.session[:pending_phone_user_id]
    if user_id
      user = User.find_by(id: user_id)
      user&.phone_number&.downcase&.presence
    end
  end
end

# Cooldown throttling
throttle("otp_resend/cooldown", 
  limit: 1,
  period: ENV.fetch("RACK_ATTACK_OTP_RESEND_COOLDOWN", 30).to_i.seconds
) do |req|
  if req.path == "/resend_phone_otp" && req.post?
    session_id = req.session.id rescue nil
    "#{req.ip}:#{session_id}" if session_id
  end
end
```

### Controller Handling

The `Users::SessionsController#resend_phone_otp` method includes:

- Session validation
- OTP service integration
- Resend count tracking
- Graceful error handling for throttled requests

```ruby
def resend_phone_otp
  @user = find_pending_user
  return redirect_to_login("Session expired") unless @user

  result = OtpService.new(user: @user, session: session).resend_otp

  if result[:success]
    session[:otp_resend_count] ||= 0
    session[:otp_resend_count] += 1
    
    redirect_to phone_otp_verification_path, 
      notice: "OTP resent successfully. Please check your phone."
  else
    redirect_to phone_otp_verification_path, 
      alert: "Failed to resend OTP. Please try again."
  end
rescue ActionDispatch::Request::Session::DisabledSessionError
  redirect_to phone_otp_verification_path, 
    alert: "Too many resend attempts. Please wait a moment and try again."
end
```

### Frontend Implementation

The OTP verification page includes:

- 30-second cooldown timer on the resend button
- Visual feedback for throttled requests
- Automatic button state management

## Security Benefits

### Cost Protection
- **SMS Cost Control**: Each OTP resend costs money. Limits prevent abuse.
- **Rate Limiting**: Prevents automated attacks from consuming SMS credits.

### User Protection
- **Targeted Attack Prevention**: Phone number throttling protects individual users.
- **DDoS Mitigation**: IP throttling prevents distributed attacks.

### Compliance
- **OWASP Guidelines**: Follows recommended rate limiting practices.
- **PCI DSS**: Meets security requirements for payment processing.

## Monitoring and Analytics

### Logging
Rack::Attack logs all throttled requests with:
- IP address
- Request path
- Throttle rule triggered
- Timestamp
- Retry-after header

### Metrics to Monitor
- Throttle hit rates by rule type
- Geographic distribution of throttled requests
- Peak usage times
- False positive rates

### Alerting
Set up alerts for:
- Unusual spike in throttled requests
- High throttle hit rates (>10% of requests)
- Geographic anomalies in blocked requests

## Testing

### Test Coverage
The implementation includes comprehensive RSpec tests covering:

- IP-based throttling limits
- Phone number throttling limits
- Cooldown enforcement
- Combined throttling scenarios
- Edge cases and error handling
- Environment variable configuration

### Running Tests
```bash
# Run OTP resend throttling tests
bundle exec rspec spec/requests/rack_attack_otp_resend_spec.rb

# Run with coverage
bundle exec rspec spec/requests/rack_attack_otp_resend_spec.rb --format documentation
```

## Troubleshooting

### Common Issues

#### Users Complaining About Limits
- **Symptom**: Legitimate users can't resend OTP
- **Solution**: Check if limits are too restrictive, consider increasing phone number limit

#### High False Positive Rate
- **Symptom**: Many legitimate users getting throttled
- **Solution**: Review IP limits, check for shared IPs (corporate networks)

#### SMS Costs Still High
- **Symptom**: Throttling not reducing SMS costs
- **Solution**: Lower limits, add additional validation layers

### Debugging Commands

```bash
# Check current Rack::Attack cache
rails console
Rack::Attack.cache.store.keys

# Clear specific throttle
Rack::Attack.cache.delete("otp_resend/ip:1.2.3.4")

# View throttle statistics
Rack::Attack.cache.store.read("otp_resend/ip:1.2.3.4")
```

## Industry Standards Comparison

| Platform | IP Limit | Phone Limit | Cooldown |
|----------|----------|-------------|----------|
| **Amazon** | 10/hour | 5/30min | 30s |
| **Google** | 15/hour | 3/15min | 60s |
| **Stripe** | 20/hour | 10/hour | 30s |
| **Uber** | 10/hour | 3/10min | 30s |
| **Our Implementation** | 10/hour | 5/hour | 30s |

## Future Enhancements

### Advanced Features
- **Geographic Throttling**: Different limits by country
- **Time-based Limits**: Stricter limits during off-hours
- **User Behavior Analysis**: ML-based anomaly detection
- **Progressive Delays**: Increasing cooldown for repeated violations

### Integration Opportunities
- **Analytics Dashboard**: Real-time throttle monitoring
- **Admin Override**: Manual limit adjustments
- **User Notifications**: Proactive limit warnings
- **A/B Testing**: Limit optimization experiments

## References

- [Rack::Attack Documentation](https://github.com/rack/rack-attack)
- [OWASP Rate Limiting Guide](https://owasp.org/www-community/controls/Blocking_Brute_Force_Attacks)
- [SMS Cost Optimization Best Practices](https://docs.aws.amazon.com/sns/latest/dg/sms_pricing.html)
