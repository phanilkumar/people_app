namespace :rack_attack do
  desc "Block an IP via cache (Solid Cache in prod). Usage: rake rack_attack:block_ip[ip,ttl_seconds]"
  task :block_ip, [ :ip, :ttl ] => :environment do |_, args|
    ip = args[:ip].to_s.strip
    ttl = args[:ttl].to_i
    ttl = 86_400 if ttl <= 0
    if ip.empty?
      abort "IP is required. Example: rake rack_attack:block_ip[1.2.3.4,86400]"
    end
    key = "blocked:#{ip}"
    Rails.cache.write(key, true, expires_in: ttl)
    puts "Blocked #{ip} for #{ttl} seconds (key=#{key})"
  end

  desc "Unblock an IP via cache. Usage: rake rack_attack:unblock_ip[ip]"
  task :unblock_ip, [ :ip ] => :environment do |_, args|
    ip = args[:ip].to_s.strip
    if ip.empty?
      abort "IP is required. Example: rake rack_attack:unblock_ip[1.2.3.4]"
    end
    key = "blocked:#{ip}"
    Rails.cache.delete(key)
    puts "Unblocked #{ip} (deleted key #{key})"
  end

  desc "List currently blocked IP keys (best-effort; MemoryStore only)."
  task list_blocked: :environment do
    store = Rails.cache
    if store.respond_to?(:data)
      keys = store.data.keys.grep(/^blocked:/)
      puts(keys.empty? ? "No blocked IPs in cache." : keys.join("\n"))
    else
      puts "Listing blocked IPs is not supported for this cache store."
    end
  end
end
