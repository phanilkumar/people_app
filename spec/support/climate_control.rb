# frozen_string_literal: true

# Minimal inline replacement for climate_control gem used in specs.
module ClimateControl
  def self.modify(vars)
    backup = {}
    vars.each do |k, v|
      k = k.to_s
      backup[k] = ENV.key?(k) ? ENV[k] : :__unset__
      ENV[k] = v
    end
    yield
  ensure
    backup.each do |k, v|
      if v == :__unset__
        ENV.delete(k)
      else
        ENV[k] = v
      end
    end
  end
end



