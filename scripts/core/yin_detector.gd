class_name YinDetector
extends RefCounted

# Pure GDScript implementation of the YIN fundamental frequency estimator
# (de Cheveigné & Kawahara, 2002) with RMS silence gate and parabolic interpolation.

static func compute_rms(samples: PackedFloat32Array) -> float:
	var n := samples.size()
	if n == 0:
		return 0.0
	var sum_sq := 0.0
	for i in range(n):
		var s := samples[i]
		sum_sq += s * s
	return sqrt(sum_sq / float(n))


static func detect(
	samples: PackedFloat32Array,
	sample_rate: float,
	min_freq: float = 75.0,
	max_freq: float = 1100.0,
	threshold: float = 0.16,
	rms_gate: float = 0.012
) -> Dictionary:
	var result := {
		"detected": false,
		"frequency": 0.0,
		"confidence": 0.0,
		"rms": 0.0,
	}

	var n := samples.size()
	if n < 256 or sample_rate <= 0.0:
		return result

	var rms := compute_rms(samples)
	result["rms"] = rms
	if rms < rms_gate:
		return result

	var half_n := int(n / 2)
	var min_lag := maxi(2, int(floor(sample_rate / max_freq)))
	var max_lag := mini(half_n - 1, int(ceil(sample_rate / min_freq)))
	if max_lag <= min_lag + 2:
		return result

	var diff := PackedFloat32Array()
	diff.resize(max_lag + 1)
	diff[0] = 0.0

	# Step 1 & 2: Difference function d(tau)
	for tau in range(1, max_lag + 1):
		var sum := 0.0
		for j in range(half_n):
			var delta := samples[j] - samples[j + tau]
			sum += delta * delta
		diff[tau] = sum

	# Step 3: Cumulative mean normalized difference function d'(tau)
	var cmnd := PackedFloat32Array()
	cmnd.resize(max_lag + 1)
	cmnd[0] = 1.0
	var running_sum := 0.0
	for tau in range(1, max_lag + 1):
		running_sum += diff[tau]
		if running_sum > 0.0:
			cmnd[tau] = diff[tau] * float(tau) / running_sum
		else:
			cmnd[tau] = 1.0

	# Step 4: Absolute threshold search for first local minimum below threshold
	var tau_estimate := -1
	var tau := min_lag
	while tau <= max_lag:
		if cmnd[tau] < threshold:
			while tau + 1 <= max_lag and cmnd[tau + 1] < cmnd[tau]:
				tau += 1
			tau_estimate = tau
			break
		tau += 1

	# Fallback: global minimum in range if reasonably periodic
	if tau_estimate == -1:
		var best_val := 1.0
		var best_tau := -1
		for t in range(min_lag, max_lag + 1):
			if cmnd[t] < best_val:
				best_val = cmnd[t]
				best_tau = t
		if best_val < 0.28 and best_tau > 0:
			tau_estimate = best_tau
		else:
			return result

	# Step 5: Parabolic interpolation around tau_estimate for sub-sample precision
	var better_tau := float(tau_estimate)
	if tau_estimate > min_lag and tau_estimate < max_lag:
		var s0 := cmnd[tau_estimate - 1]
		var s1 := cmnd[tau_estimate]
		var s2 := cmnd[tau_estimate + 1]
		var denom := 2.0 * (2.0 * s1 - s2 - s0)
		if absf(denom) > 1e-9:
			var shift := (s2 - s0) / denom
			if absf(shift) < 1.0:
				better_tau += shift

	if better_tau <= 0.0:
		return result

	var freq := sample_rate / better_tau
	if freq < min_freq or freq > max_freq:
		return result

	result["detected"] = true
	result["frequency"] = freq
	result["confidence"] = clampf(1.0 - cmnd[tau_estimate], 0.0, 1.0)
	return result
